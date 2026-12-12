// admob-ssv — نقطة الـcallback اللي AdMob بتنادّيها بعد ما العميل يكمّل إعلان مكافأة.
//
// ليه دي موجودة: `zad_ad_reward_grant` بتتنادى من الكلاينت، وهي محكومة بالهوية
// وبفاصل ١٠ ثواني وسقف ٣٠/يوم وجدول تدقيق — بس **مفيش فيها إثبات إن الإعلان اتشاف
// أصلاً**. مستخدم مسجّل دخول يقدر ينادي الـRPC مباشرة وياخد رصيد. SSV هو الإثبات:
// جوجل هي اللي بتنادي، والتوقيع بمفتاحها هو اللي بيميّز نداءها عن أي نداء تاني.
//
// الحساب اتفتح ٢٠٢٦-١٠-١٣، والتطبيق بيعرض الإعلان من «شاهد وخد» (WatchAdButton) وبيحط
// user_id في custom_data، وبعده «:chat|voice|scan» لو الإعلان لحصة خلصت. المنحة من هنا بس: zad_ad_reward_grant مقفولة على service_role.
//
// التسجيل:
//   AdMob → Ad unit → Server-side verification → Callback URL:
//   https://<project>.supabase.co/functions/v1/admob-ssv
//   ولازم verify_jwt = false في config.toml — جوجل مش بتبعت Authorization.

import { createClient } from "jsr:@supabase/supabase-js@2";
import {
  b64urlToBytes,
  derToRawSignature,
  grantTarget,
  isFreshTimestamp,
  isOurAdUnit,
  pickKey,
  rewardedUnits,
  rewardKind,
  signedContentCandidates,
  type VerifierKey,
} from "./verify.ts";
import { redeemReward } from "./redeem.ts";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_ROLE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const KEYS_URL = "https://gstatic.com/admob/reward/verifier-keys.json";
const REWARDED_UNITS = rewardedUnits(Deno.env.get("ZAD_ADMOB_REWARDED_UNITS"));

// جوجل بتدوّر المفاتيح، فالكاش بـTTL بدل تثبيت في الكود. ساعة كفاية: الدوران
// نادر، وإعادة الجلب أرخص من رفض منحة صحيحة بمفتاح جديد.
let keyCache: { at: number; keys: VerifierKey[] } | null = null;

async function verifierKeys(): Promise<VerifierKey[]> {
  if (keyCache && Date.now() - keyCache.at < 60 * 60 * 1000) return keyCache.keys;
  const res = await fetch(KEYS_URL);
  if (!res.ok) throw new Error(`verifier keys HTTP ${res.status}`);
  const json = await res.json();
  const keys: VerifierKey[] = (json?.keys ?? []).map((k: Record<string, unknown>) => ({
    keyId: Number(k.keyId),
    pem: k.pem as string | undefined,
    base64: k.base64 as string,
  }));
  keyCache = { at: Date.now(), keys };
  return keys;
}

async function signatureValid(content: string, sigB64Url: string, key: VerifierKey): Promise<boolean> {
  const raw = derToRawSignature(b64urlToBytes(sigB64Url));
  if (!raw) return false;
  const spki = b64urlToBytes(key.base64);
  const pub = await crypto.subtle.importKey(
    "spki",
    spki,
    { name: "ECDSA", namedCurve: "P-256" },
    false,
    ["verify"],
  );
  return await crypto.subtle.verify(
    { name: "ECDSA", hash: "SHA-256" },
    pub,
    raw,
    new TextEncoder().encode(content),
  );
}

Deno.serve(async (req: Request) => {
  // AdMob بتنادي بـGET. أي حاجة تانية مش منها.
  if (req.method !== "GET") return new Response("method not allowed", { status: 405 });

  const url = new URL(req.url);
  const q = url.search.startsWith("?") ? url.search.slice(1) : url.search;
  const sig = url.searchParams.get("signature");
  const keyId = url.searchParams.get("key_id");

  const candidates = signedContentCandidates(q);
  if (!candidates.length || !sig || !keyId) {
    return new Response("bad request", { status: 400 });
  }

  let signed: string | undefined;
  try {
    const key = pickKey(await verifierKeys(), keyId);
    if (!key) return new Response("unknown key", { status: 400 });
    for (const c of candidates) {
      if (await signatureValid(c, sig, key)) {
        signed = c;
        break;
      }
    }
  } catch (e) {
    console.error("admob-ssv verification error:", e);
    // فشل جلب المفاتيح مش سبب نمنح: الرفض هنا أأمن من المنح على الشك.
    return new Response("verification unavailable", { status: 503 });
  }
  if (signed === undefined) {
    console.warn("admob-ssv: bad signature", { keyId });
    return new Response("bad signature", { status: 403 });
  }

  // البارامترات من النص اللي اتوقّع بالظبط، مش من الرابط: لو اتقرت من الرابط، «&» مترمّزة
  // أو بارامتر بعد التوقيع يغيّر transaction_id من غير ما التوقيع يتكسر.
  const p = new URLSearchParams(signed);
  const txId = p.get("transaction_id");
  if (!txId) return new Response("bad request", { status: 400 });
  if (!isFreshTimestamp(p.get("timestamp"), Date.now())) {
    // إعادة تشغيل: نفس الرابط بيفضل صالح للأبد من غير نافذة زمنية.
    return new Response("stale", { status: 400 });
  }

  // custom_data هو اللي التطبيق بيحط فيه user_id وقت عرض الإعلان (وكمان user_id لو مبعوت من
  // ServerSideVerificationOptions). نداء «التحقق من عنوان URL» في كونسول AdMob بيوصل موقَّع
  // من غيره: 200 من غير منحة، وإلا الكونسول مابيحفظش الرابط.
  const userId = grantTarget(p.get("custom_data")) ?? grantTarget(p.get("user_id"));
  if (!userId) {
    console.log("admob-ssv: signed callback without a customer (console check?)", txId);
    return new Response("ok, nothing to grant", { status: 200 });
  }

  // التوقيع من جوجل، بس المفاتيح مشتركة بين كل حسابات AdMob: وحدة مش بتاعتنا = مفيش منحة.
  // 403 مش 200: ده نداء مش من إعداداتنا، ومفيش حاجة نخلي AdMob تبطّل تعيدها.
  const adUnit = p.get("ad_unit");
  if (!isOurAdUnit(adUnit, REWARDED_UNITS)) {
    console.warn("admob-ssv: signed callback from an ad unit that is not ours, nothing granted", { adUnit, txId });
    return new Response("unknown ad unit", { status: 403 });
  }

  const sb = createClient(SUPABASE_URL, SERVICE_ROLE_KEY);

  const result = await redeemReward(sb, {
    txId,
    userId,
    kind: rewardKind(p.get("custom_data")),
    adUnit: p.get("ad_unit"),
    rewardAmount: Number(p.get("reward_amount") ?? 0) || null,
  });
  return new Response(result.body, { status: result.status });
});
