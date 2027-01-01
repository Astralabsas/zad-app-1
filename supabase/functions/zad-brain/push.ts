// push.ts — إشعار FCM فوري للعميل (الوعي اللحظي للأيدجنت).
//
// الفكرة: قبل كده التنبيهات الاستباقية بتوصل عن طريق تليجرام (لو مربوط) أو إشعارات
// محلية للتطبيق فتح — يعني لو العميل قافل التطبيق ومش مربوط تليجرام، زاد بيبقى صامت.
// ده بيكمّل الحلقة: السيرفر يبعت FCM مباشر لكل جهاز مسجل في zad_fcm_tokens.
//
// المصادقة: FCM v1 API عبر OAuth2 — FIREBASE_SERVICE_ACCOUNT (service account JSON
// كامل في Supabase secrets) بيتصدّر توكن قصير العمر. مفيش legacy server key —
// جوجل لغتها، وv1 هو المسار المعتمد.
// الأمان: الـ service account سيرفر-سايد فقط. التوكنات بتتقرا بـ service-role.
// الفشل fire-and-forget: الإشعار ده تحسين، مش مسار حياة — لو وقع مفيش حاجة تتكسر.

import { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { guardHealthInference } from "../_shared/or/healthInferenceGuard.ts";
import { guardGlucose } from "../_shared/or/glucoseGuard.ts";
import { attentionMeta, attentionTake } from "../_shared/attentionCap.ts";
import { sanitizeCommerceText } from "../_shared/commissionLinks.ts";
import { QUIET_CHANNEL_ID, isUrgentPush, shouldSendQuiet } from "./quietPush.ts";
import { quietWindowOf } from "./shared.ts";
import { arabicCurrencyWord } from "../_shared/arabicText.ts";
import { wordFor } from "../_shared/notifyWording.ts";
import type { DueBill } from "../_shared/dueBills.ts";

export const FCM_V1_ENDPOINT = "https://fcm.googleapis.com/v1/projects/{project_id}/messages:send";
const TOKEN_CACHE_TTL_MS = 50 * 60 * 1000; // توكن OAuth2 صالح ساعة — نجدده قبلها بـ10 دقايق

let cachedToken: { value: string; expiresAt: number } | null = null;
let cachedProjectId = "";

export interface ServiceAccount {
  project_id: string;
  client_email: string;
  private_key: string;
}

export function parseServiceAccount(raw: string): ServiceAccount | null {
  try {
    const parsed = JSON.parse(raw);
    if (parsed?.project_id && parsed?.client_email && parsed?.private_key) {
      return parsed as ServiceAccount;
    }
    return null;
  } catch {
    return null;
  }
}

function base64UrlEncode(data: Uint8Array): string {
  let bin = "";
  for (const b of data) bin += String.fromCharCode(b);
  return btoa(bin).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

export async function getAccessToken(sa: ServiceAccount): Promise<string> {
  const now = Date.now();
  if (cachedToken && cachedProjectId === sa.project_id && cachedToken.expiresAt > now) {
    return cachedToken.value;
  }
  const header = base64UrlEncode(new TextEncoder().encode(JSON.stringify({ alg: "RS256", typ: "JWT" })));
  const claim = base64UrlEncode(new TextEncoder().encode(JSON.stringify({
    iss: sa.client_email,
    scope: "https://www.googleapis.com/auth/firebase.messaging",
    aud: "https://oauth2.googleapis.com/token",
    iat: Math.floor(now / 1000),
    exp: Math.floor(now / 1000) + 3600,
  })));
  const unsigned = `${header}.${claim}`;
  const key = await crypto.subtle.importKey(
    "pkcs8",
    pemToDer(sa.private_key) as unknown as ArrayBuffer,
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const sig = await crypto.subtle.sign("RSASSA-PKCS1-v1_5", key, new TextEncoder().encode(unsigned));
  const jwt = `${unsigned}.${base64UrlEncode(new Uint8Array(sig))}`;

  const res = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion: jwt,
    }),
  });
  if (!res.ok) throw new Error(`oauth token failed: ${res.status} ${await res.text().catch(() => "")}`);
  const data = await res.json() as { access_token: string };
  cachedToken = { value: data.access_token, expiresAt: now + TOKEN_CACHE_TTL_MS };
  cachedProjectId = sa.project_id;
  return data.access_token;
}

function pemToDer(pem: string): Uint8Array {
  const b64 = pem.replace(/-----BEGIN PRIVATE KEY-----/, "")
    .replace(/-----END PRIVATE KEY-----/, "")
    .replace(/\s+/g, "");
  const bin = atob(b64);
  const der = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) der[i] = bin.charCodeAt(i);
  return der;
}

/** `android` و`apns` للرسالة. من غير قناة: أولوية عالية بس، زي ما كان. */
export function deliveryOptions(channel?: string) {
  if (!channel) return { android: { priority: "HIGH" } };
  return {
    android: {
      priority: "HIGH",
      notification: { channel_id: channel, sound: "default", default_vibrate_timings: true },
    },
    apns: { headers: { "apns-priority": "10" }, payload: { aps: { sound: "default" } } },
  };
}

export type PushDelivery = "sent" | "no_tokens" | "no_credentials" | "failed" | "capped";

/**
 * نص إشعار «إنت؟» على الموبايل لاقتراح معاملة بنكية (٢٠٢٦-٠٩-٢٨). قبل كده السؤال كان بيروح
 * تليجرام بس لما يكون مربوط — ٤ من ٩ اقتراحات في ١٤ يوم وصلت هناك وانتهت من غير رد. دلوقتي
 * بيروح الموبايل كمان، والتطبيق بيحط عليه زرارين «أيوه، أنا» / «مش أنا».
 * الرقم والتاجر من الاقتراح نفسه؛ لو ناقصين بيقع على صيغة عامة بدل نص مكسور.
 */
export function proposalPushText(p: {
  amount?: number | null;
  currency?: string | null;
  merchant_name?: string | null;
  title?: string | null;
  txn_kind?: string | null;
}, lang: "ar" | "en" | "tr" = "ar"): { title: string; body: string } {
  const curLabel = lang === "ar" ? arabicCurrencyWord(p.currency) : (p.currency ? String(p.currency).trim() : "");
  const amount = typeof p.amount === "number" && Number.isFinite(p.amount) && p.amount > 0
    ? `${Number(p.amount.toFixed(2))}${curLabel ? ` ${curLabel}` : ""}`
    : null;
  const who0 = (p.merchant_name ?? p.title ?? "").trim();
  if (lang === "en" || lang === "tr") {
    const en = lang === "en";
    const verb = p.txn_kind === "income" ? (en ? "Received" : "Geldi") : p.txn_kind === "transfer" ? (en ? "Transferred" : "Havale") : (en ? "Charged" : "Çekildi");
    return {
      title: amount ? `${verb} ${amount} — ${en ? "was it you?" : "sen miydin?"}` : (en ? "Zad needs your opinion" : "Zad'ın görüşüne ihtiyacı var"),
      body: who0
        ? (en ? `${who0}. Confirm it, or tell me it wasn't you.` : `${who0}. Onayla ya da ben değildim de.`)
        : (en ? "A bank transaction is waiting for your confirmation." : "Onayını bekleyen bir banka işlemi var."),
    };
  }
  const verb = p.txn_kind === "income" ? "دخلك" : p.txn_kind === "transfer" ? "اتحوّل" : "اتخصم";
  const who = (p.merchant_name ?? p.title ?? "").trim();
  return {
    title: amount ? `${verb} ${amount} — إنت؟` : "زاد محتاج رأيك",
    body: who
      ? `${who}. أكّدها أو قولي مش إنت من هنا.`
      : "في معاملة بنكية مستنية تأكيدك — أكّدها أو قولي مش إنت من هنا.",
  };
}

/**
 * بيبعت إشعار FCM لكل أجهزة العميل. fire-and-forget — بيرجع الحالة بس للتشخيص.
 * نص الرسالة بيتاخد زي ما هو (نفس النص اللي بيتكتب في الرؤى/تليجرام).
 */
export async function pushToDevice(
  sb: SupabaseClient,
  userId: string,
  title: string,
  body: string,
  // بند 32.2 — بيتحط كما هو في data payload بتاع FCM. المستهلك الحالي الوحيد:
  // ZadFirebaseMessagingService بيقرا data.route ليقرر أي شاشة تتفتح لما العميل يدوس
  // على الإشعار، بدل ما يفتح الرئيسية العادية من غير سياق دايمًا.
  extraData?: Record<string, string>,
  // data-only: من غير بلوك notification. أندرويد بيعرض إشعارات notification بنفسه والتطبيق
  // في الخلفية، فكود التطبيق عمره ما بيشتغل — ولحظات الصوت محتاجة التطبيق هو اللي يستلم
  // عشان يتكلم بصوت زاد (ZadFirebaseMessagingService).
  dataOnly = false,
  // 4.2: عدّي على سقف الانتباه اليومي (ZAD_ATTENTION_CAP). من غيره الإرسال زي ما هو.
  // من غير الباراميتر: مستعجل (isUrgentPush) بيعدّي دايماً، والباقي بيتحسب. `false` = اتحسب قبل كده (لحظات الصوت، ردود الدعم).
  attention?: { critical: boolean } | false,
  // قناة أندرويد (شات العيلة / الطوارئ): بصوت واهتزاز والتطبيق مقفول. تطبيق قديم من غير
  // القناة بيعرضه على القناة الافتراضية اللي في المانيفست.
  channel?: string,
  // What a person typed inside title/body. Given (even empty) = word it for the account; absent = as written.
  typed?: readonly string[],
): Promise<PushDelivery> {
  // م٧.١٢: ولا إشعار استباقي بيستنتج مرض أو حمل العميل ماقالوش.
  title = guardGlucose(guardHealthInference(title).text, body).text;
  body = guardGlucose(guardHealthInference(body).text, title).text;
  if (typed) ({ title, message: body } = await wordFor(sb, userId, title, body, typed));
  // The held title is stored after the guards: nothing inferred reaches the evening digest either.
  if (attention !== false) {
    const meta = attentionMeta(extraData?.moment);
    if (!await attentionTake(sb, userId, "push", attention?.critical ?? isUrgentPush(extraData),
      { priority: meta.priority, topic: meta.topic, title })) return "capped";
  }
  try {
    const saRaw = Deno.env.get("FIREBASE_SERVICE_ACCOUNT") ?? "";
    if (!saRaw) return "no_credentials";
    const sa = parseServiceAccount(saRaw);
    if (!sa) {
      console.error("FIREBASE_SERVICE_ACCOUNT set but not a valid service-account JSON");
      return "no_credentials";
    }

    // ٤.٩: في ساعات الهدوء غير المستعجل بيروح على قناة صامتة وبلوك notification (مش data-only: التطبيق كان هيرن).
    let quiet = false;
    try {
      const { data: u } = await sb.from("zad_users").select("country,timezone,sleep_bed,sleep_wake").eq("id", userId).maybeSingle();
      const row = u as { country?: string | null; timezone?: string | null; sleep_bed?: string | null; sleep_wake?: string | null } | null;
      let tz = row?.timezone || "";
      if (!tz) tz = String((await sb.rpc("zad_market_timezone", { p_country: row?.country ?? null })).data ?? "") || "Africa/Cairo";
      quiet = shouldSendQuiet(Date.now(), tz, quietWindowOf(row?.sleep_bed, row?.sleep_wake), extraData, (attention || undefined)?.critical ?? false);
    } catch { /* مانعرفش ⇒ زي الأول */ }
    if (quiet) dataOnly = false;

    const { data: rows } = await sb.from("zad_fcm_tokens")
      .select("token")
      .eq("user_id", userId);
    const tokens = (rows ?? []).map((r: { token: string }) => r.token).filter(Boolean);
    if (!tokens.length) return "no_tokens";

    const accessToken = await getAccessToken(sa);
    const endpoint = FCM_V1_ENDPOINT.replace("{project_id}", sa.project_id);
    let anySent = false;

    await Promise.all(tokens.map(async (token: string) => {
      try {
        const res = await fetch(endpoint, {
          method: "POST",
          headers: {
            "Content-Type": "application/json",
            "Authorization": `Bearer ${accessToken}`,
          },
          body: JSON.stringify({
            message: {
              token,
              ...(dataOnly ? {} : { notification: { title, body } }),
              data: { title, body, ...extraData, ...(channel && !quiet ? { channel } : {}) },
              ...(quiet
                ? { android: { priority: "NORMAL", notification: { channel_id: QUIET_CHANNEL_ID } } }
                : deliveryOptions(dataOnly ? undefined : channel)),
            },
          }),
        });
        if (res.ok) {
          anySent = true;
          return;
        }
        // توكن مات (UNREGISTERED/INVALID_ARGUMENT على التوكن) → نمسحه عشان المرة الجاية ميفشلش
        // الجسم بيتقرا مرة واحدة ويتسجل في كل فرع. ٢٠٢٦-٠٩-٢٩: توكن اتسجل ١٩:٠٦ واتبعتله
        // ٢٠:٠٠ ففشل واختفى، ومفيش سطر لوج واحد يقول ليه — فرع 404 كان بيمسح ساكت، والفرع
        // الأخير كان بيطبع "" دايماً (`.then?.(() => "")` بترمي النص).
        const errText = await res.text().catch(() => "");
        if (res.status === 404) {
          console.error("FCM v1 404 — token removed:", errText.slice(0, 300));
          await sb.from("zad_fcm_tokens").delete().eq("token", token);
        } else if (res.status === 400) {
          if (errText.includes("UNREGISTERED") || errText.includes("not a valid FCM registration token")) {
            console.error("FCM v1 400 unregistered — token removed:", errText.slice(0, 300));
            await sb.from("zad_fcm_tokens").delete().eq("token", token);
          } else {
            console.error("FCM v1 400:", errText.slice(0, 300));
          }
        } else {
          console.error(`FCM v1 send failed ${res.status}:`, errText.slice(0, 300));
        }
      } catch (e) {
        console.error("FCM token send threw:", e);
      }
    }));
    return anySent ? "sent" : "failed";
  } catch (e) {
    console.error("pushToDevice failed:", e);
    return "failed";
  }
}

export type TelegramDelivery = "delivered" | "not_linked" | "no_secret" | "failed";

/**
 * بيبعت العنوان والنص لتليجرام العميل عن طريق `zad-telegram-bot?job=realtime_push` —
 * نفس المسار اللي تريجرات الداتابيز بتستخدمه. الفانكشن دي مابتعرفش توكن البوت ولا
 * chat_id: البوت هو اللي بيحلّ الربط وبيبعت، وبيرجّع `delivered:false` لو العميل مش مربوط.
 *
 * ليه موجودة: نتايج المهام الاستباقية كانت بتروح لـ`app_notifications` وFCM بس. قياس
 * 2026-09-13: FCM صفر توكن، يعني ٥ مهام استباقية اتنفذت النهاردة ووقفت في قايمة جوه
 * التطبيق — و3 من 4 مستخدمين حقيقيين مربوطين تليجرام من غير مايوصلهم حاجة.
 *
 * fire-and-forget زي `pushToDevice`: المهمة اتنفذت خلاص، فشل التوصيل مايرجّعهاش.
 * بس الفشل بيتسجّل بصوت (مش بيتبلع) — نفس درس المراقبة اللي اتقفل النهاردة.
 */
export async function pushToTelegram(
  userId: string,
  title: string,
  body: string,
  fetchImpl: typeof fetch = fetch,
  // معرّف المهمة الاستباقية: البوت بيحط تحت الرسالة أزرار رفض بتكتب في zad_memory
  // (20260913190000)، والماسح بيقرا الكتم ده. من غيره الرسالة بتتبعت من غير أزرار.
  dismissTaskId?: string,
  // تنبيه حرج: البوت بيبعت فويس بصوت زاد بعد النص (zad-telegram-bot/voiceAlert.ts).
  voice = false,
  // اسم اللحظة (listener_gap_alert، dose_missed...) — البوت بيحوّله لمشاعر الصوت من
  // `_shared/zadVoice.ts`، فنفس الموقف بيتقال بنفس الإحساس في كل القنوات.
  moment?: string,
  // كلام الفويس لو مختلف عن نص الرسالة (بلهجة وإحساس بدل عنوان وأرقام).
  speech?: string,
  // الإحساس المختار للموقف ده (voiceMoments) — بيكسب على إحساس اللحظة الثابت في البوت.
  emotion?: string,
  // تنبيه جرعة (أو قفلة يوم، حسب `moment`): معرّف صف zad_voice_moments. البوت بيحوّله لزرار «✅ أخدت الجرعة»
  // بيكتب في الداتابيز مباشرة من غير ما يعدّي على فهم الموديل للكلام (٢٠٢٦-٠٩-١٩).
  doseMomentId?: string,
  // رسالة محل: رابط خرايط المحل (storeMapUrl) — البوت بيحطه زرار «📍 افتح على الخريطة».
  mapUrl?: string,
  // لينكات أمازون لصنف خلص (restockLink.ts) — البوت بيحط لكل واحد زرار «🛒 … على أمازون».
  amazonLinks?: Array<{ name: string; url: string }>,
  // نداء الرفيق (petCall.ts): البوت بيحط زرارين بيفتحوا التطبيق (petCallKeyboard) بدل أزرار الرفض
  // العامة — «الرقم غلط» و«عرفت خلاص» مالهمش معنى تحت «زادو عطشان» (المالك ٤/١١).
  petNeed?: "hungry" | "thirsty",
  // حدث حياة من إشعار (ZAD_PLAN ٢.٨): البوت بيحط [✅ سجّله وفكّرني] [🙅 لأ] لو فيه ميعاد جاي، وزرار الرابط لو https.
  lifeEvent?: { id: string; offered: boolean; link: string | null },
  // 4.2: العنصر ده اتحسب على سقف الانتباه قبل كده (على الموبايل أو لحظة الصوت)، فالبوت مايحسبوش تاني.
  attentionCounted = false,
  // طلب من العيلة (errand): البوت بيحط تحته [هعملها] [مش هقدر] (errandKeyboard) والرد بيمشي على execAnswerMemberRequest.
  errandId?: string,
  // As in pushToDevice; the bot words the message only when this is sent.
  typed?: readonly string[],
  // A bill reminder's bills: the bot puts «دفعته» per bill and «لسه» under it.
  bills?: readonly DueBill[],
): Promise<TelegramDelivery> {
  // م٧.١٢: نفس حارس الاستنتاج الصحي على قناة تليجرام.
  title = guardGlucose(guardHealthInference(title).text, body).text;
  body = sanitizeCommerceText(guardGlucose(guardHealthInference(body).text, title).text);
  if (speech) speech = guardGlucose(speech, `${title}\n${body}`).text;
  const secret = Deno.env.get("ZAD_REALTIME_PUSH_SECRET");
  const baseUrl = Deno.env.get("SUPABASE_URL");
  if (!secret || !baseUrl) {
    console.error("[pushToTelegram] ZAD_REALTIME_PUSH_SECRET or SUPABASE_URL not set — skipping Telegram delivery.");
    return "no_secret";
  }
  try {
    const res = await fetchImpl(`${baseUrl}/functions/v1/zad-telegram-bot?job=realtime_push`, {
      method: "POST",
      headers: { "Content-Type": "application/json", "X-Realtime-Push-Secret": secret },
      // حد تليجرام 4096 حرف للرسالة كلها (العنوان + سطرين + النص).
      body: JSON.stringify({
        user_id: userId, title, body: body.slice(0, 3500),
        ...(attentionCounted ? { attention_counted: true } : {}),
        ...(errandId ? { errand_id: errandId } : {}),
        ...(typed ? { typed } : {}),
        ...(bills?.length ? { bills } : {}),
        ...(dismissTaskId ? { dismiss_task_id: dismissTaskId } : {}),
        ...(voice ? { voice: true } : {}),
        ...(voice && moment ? { moment } : {}),
        ...(voice && speech ? { speech: speech.slice(0, 600) } : {}),
        ...(voice && emotion ? { emotion } : {}),
        // قفلة اليوم (20261019140000) بتاخد نفس المعرّف بأزرارها هي: [تمام كده] [صرفت كاش] [في حاجة ناقصة].
        // و«ده المرتب؟» (20261025001500) بزرارين: [ابدأ الدورة من النهارده] [لأ، مش المرتب].
        // `moment` هنا من غير شرط الصوت: تحية الصبح بتتبعت بصوت، وزرار العرض لازم يوصل معاها.
        ...(doseMomentId
          ? moment === "close_day" ? { close_day_moment_id: doseMomentId }
          : moment === "salary_cycle" ? { salary_moment_id: doseMomentId }
          // عرض الصبح (ZAD_PLAN ٤.٢٠): [🛒 ضيفه لقايمتي] [🙅 مش مهتم].
          : moment === "morning_greeting" ? { deal_moment_id: doseMomentId }
          : moment === "appointment_went_check" ? { appointment_moment_id: doseMomentId }
          : moment === "child_appointment_check" ? { appointment_moment_id: doseMomentId, appointment_child: true }
          : moment === "urgent_sos_unacked" ? { sos_moment_id: doseMomentId }
          : { dose_moment_id: doseMomentId }
          : {}),
        ...(mapUrl ? { map_url: mapUrl } : {}),
        ...(amazonLinks?.length ? { amazon_links: amazonLinks } : {}),
        ...(petNeed ? { pet_need: petNeed } : {}),
        ...(lifeEvent ? { life_event_id: lifeEvent.id, life_event_offer: lifeEvent.offered, life_event_link: lifeEvent.link } : {}),
      }),
    });
    const text = await res.text();
    if (!res.ok) {
      console.error(`[pushToTelegram] realtime_push HTTP ${res.status}: ${text.slice(0, 200)}`);
      return "failed";
    }
    let parsed: { delivered?: boolean } = {};
    try { parsed = JSON.parse(text); } catch { /* رد مش JSON = مش متوقع */ }
    return parsed.delivered === true ? "delivered" : "not_linked";
  } catch (e) {
    console.error("[pushToTelegram] failed:", e);
    return "failed";
  }
}

/** One message on the phone and on Telegram, counted once against the day's cap. */
export const tellPerson = (
  sb: SupabaseClient,
  extra?: Record<string, string>,
  attention?: { critical: boolean } | false,
  send: { pushToDevice: typeof pushToDevice; pushToTelegram: typeof pushToTelegram } = { pushToDevice, pushToTelegram },
) =>
  async (userId: string, title: string, body: string): Promise<PushDelivery> => {
    const phone = await send.pushToDevice(sb, userId, title, body, extra, false, attention);
    if (phone === "capped") return "capped";
    const tg = await send.pushToTelegram(
      userId, title, body, undefined, undefined, false, undefined, undefined, undefined,
      undefined, undefined, undefined, undefined, undefined, true,
    );
    return phone !== "sent" && tg === "delivered" ? "sent" : phone;
  };

/**
 * The app's own notifications page. Most relatives have no push permission and no Telegram, so without this row
 * «كريم وافق» never reached the person who asked. No Telegram copy: bot_push stays false.
 */
export async function toInbox(sb: SupabaseClient, userId: string, title: string, body: string, typed: readonly string[] = []): Promise<boolean> {
  try {
    const safeTitle = guardGlucose(guardHealthInference(title).text, body).text;
    const said = await wordFor(sb, userId, safeTitle, guardGlucose(guardHealthInference(body).text, safeTitle).text, typed);
    const { error } = await sb.from("app_notifications").insert({ user_id: userId, title: said.title, message: said.message });
    if (error) console.error("[inbox] not saved:", error.message);
    return !error;
  } catch (e) {
    console.error("[inbox] not saved:", e instanceof Error ? e.message : e);
    return false;
  }
}

/** News from home for one person: the app's page, then the phone, then Telegram. One that fails does not stop the next. */
export async function tellMember(sb: SupabaseClient, userId: string, title: string, body: string, typed?: readonly string[], errandId?: string): Promise<void> {
  await toInbox(sb, userId, title, body, typed);
  await pushToDevice(sb, userId, title, body, undefined, false, { critical: false }, undefined, typed).catch(() => {});
  await pushToTelegram(userId, title, body, undefined, undefined, false, undefined, undefined, undefined, undefined, undefined, undefined, undefined, undefined, !!errandId, errandId, typed).catch(() => {});
}
