// voice.ts — توليد الصوت البشري لزاد عبر Gemini TTS (بديل ElevenLabs).
//
// ليه Gemini؟
// - مفتاح GEMINI_API_KEY موجود بالفعل في المشروع (بيستخدم في zad-brain).
// - تحكم بالمشاعر عبر style prompt — ElevenLabs مش بيدعم ده بنفس المرونة.
// - عربي مدعوم رسمياً مع كشف لغة تلقائي.
//
// النموذج: gemini-2.5-flash-preview-tts — الأسرع (منخفض التأخير) ومناسب
// للمحادثة الحية. لو عايز جودة أقصى لمقاطع أطول: gemini-2.5-pro-preview-tts.
//
// الصوت الافتراضي: Aoede — ناعم إيقاعي، الأقرب لصوت أنثوي بشري جميل بالعربي.
// صوت واحد اسمه زاد (قرار المالك ٢٠٢٦-٠٩-٢٧): أي persona بيوصل — sarah_warm/karim_pro/
// pet_mascot من نسخ قديمة، أو مفيش — بيطلع Aoede بلهجة بلد الحساب.
//
// الإخراج: PCM 24kHz mono 16-bit (نفس فورمات مسار التشغيل في الأندرويد بالظبط).
// المشاعر: النص بيتغلف بتعليمات أسلوب حسب سياق الرسالة (styleForText).

// ⚠️ الافتراضي لازم يفضل موديل TTS حقيقي. كان `gemini-2.0-flash` وده مش موديل صوت
// أصلاً، وسلسلة الاحتياط كانت `gemini-2.0-flash-exp` و`gemini-1.5-flash` — التلاتة
// بيرجّعوا 404 على المشروع ده، فكل نداء صوت كان بيخلص 502 والتطبيق بيسقط على TTS
// أندرويد الآلي. `voice-selftest` كان افتراضيه صح طول الوقت، فالفحص الذاتي كان أخضر
// والإنتاج ميت — نفس المتغير، افتراضيين مختلفين. متحقَّق حي 2026-09-12: الموديل ده
// رجّع 77504 بايت صوت بصوت Aoede.
import { buildTtsPrompt, countryCode, emotionForMoment, GEMINI_TTS_CHAIN, inferEmotion, isVoiceEmotion, PERSONA_VOICES, voiceForPersona, type VoiceEmotion, type ZadVoiceGender } from "../_shared/zadVoice.ts";
import { type AzureSpeechConfig, requestAzureVoice } from "../_shared/azureVoice.ts";
import { groqSaudiPcm } from "../_shared/groqVoice.ts";
import { accountRefused, type ChainStep, runVoiceChain, type VoiceBudgetGuard, type VoiceChainStore, worstStatus } from "../_shared/voiceChain.ts";
import { authorizeGoogleSpend } from "../_shared/budgetGuard.ts";
import { pcmFromAudio, trimRunawaySpeech } from "../_shared/ttsTrim.ts";
import { cutSpokenTail } from "../_shared/ttsTail.ts";
import { TTS_SAMPLE_RATE } from "../_shared/ttsTrim.ts";

/**
 * إحساس رد الشات كله: من أول جملة فيه (`feeling_from` من التطبيق)، ونفس الإحساس لكل
 * حتة في الرد. كان كل جملة بتاخد إحساس من كلامها («صوتين»)، وبعدها كله بقى «warm» ثابت
 * (#51) فالرد طلع من غير مشاعر. أول جملة واحدة لكل الحتت = مشاعر وصوت واحد (٢٠٢٦-١٠-٠٢).
 * نسخة تطبيق قديمة مابتبعتهاش ⇒ «warm» زي #51.
 */
export function chatReplyEmotion(feelingFrom: unknown): VoiceEmotion {
  return typeof feelingFrom === "string" && feelingFrom.trim()
    ? inferEmotion(feelingFrom.slice(0, 400))
    : "warm";
}

// الافتراضي = أول السلسلة (الثابت، ٢٠٢٦-١٠-١٧)؛ السر GEMINI_TTS_MODEL لو متحط بيغلب.
export const GEMINI_TTS_MODEL = Deno.env.get("GEMINI_TTS_MODEL") ?? GEMINI_TTS_CHAIN[0];
/**
 * سقف المحاولة الواحدة، على قد طول الجملة. كان ١٠ ثواني وهو أطول من [TTS_POOL_BUDGET_MS]: موديل معلّق
 * كان بياكل الميزانية كلها والموديل الأخف مايتجربش أبداً (إنتاج ٢٠٢٦-١٢-٢٣: كل طلبات الصوت وقعت بعد ١١٫٥ ثانية).
 */
export function ttsAttemptTimeoutMs(text: string): number {
  return Math.min(7_000, 4_000 + text.length * 10);
}
/** موديل علّق مرة بيتجرب في الآخر لمدة كده. */
const TTS_HUNG_MS = 2 * 60_000;

/**
 * حالة المسبح بين الطلبات (جوه نفس الـinstance).
 *
 * كل طلب صوت كان بيبدأ من المفتاح الأول: مفتاح خلصت كوتته في الدقيقة (TTS المجاني ضيق
 * جداً — نداء واحد ورا التاني رجّع 429، ٢٠٢٦-٠٩-٢٩) كان بيتجرب الأول في كل جملة. ومع حد
 * ٢٠ ثانية لكل محاولة، ٥ مفاتيح × موديلين كانوا ممكن ياخدوا دقايق قبل Azure — «المساعد
 * الصوتي بيأخر في الرد آوي». دلوقتي: البداية بتلف، والمفتاح اللي رجّع 429 بيرتاح دقيقة،
 * وكل محاولات Gemini ليها سقف وقت واحد.
 */
export interface TtsPoolState {
  cursor: number;
  coolingUntil: Map<number, number>;
  /**
   * `مفتاح|موديل` اللي رجّع 429 — الكوتة لكل موديل على كل مفتاح. الزوج اللي خلص بيتساب
   * لحد ما يرتاح، بدل ما كل جملة تجربه تاني وتستنى رفضه (٢٠٢٦-٠٩-٣٠: «المساعد الصوتي
   * بياخد ٤٠ ثانية»). ولو كل الأزواج مرتاحة، Gemini بيتساب فوراً لـAzure.
   */
  pairCoolingUntil: Map<string, number>;
  /** موديل ماردّش في وقته (مش 429): بيتجرب في الآخر لحد ما يرتاح. */
  hungUntil: Map<string, number>;
}

export function freshTtsPool(): TtsPoolState {
  return { cursor: 0, coolingUntil: new Map(), pairCoolingUntil: new Map(), hungUntil: new Map() };
}

const sharedTtsPool = freshTtsPool();
// المفاتيح المجانية بعد المدفوع (ZAD_FREE_AFTER_PAID): مسبح لوحده عشان ترتيب المفاتيح (ttsKeyOrder) مايبدأش بيهم.
const freeAfterPaidTtsPool = freshTtsPool();
const TTS_COOLDOWN_MS = 60_000;
/** كوتة اليوم خلصت على الزوج ده (`...PerDay...` في رد 429): مفيش فايدة نجربه تاني قريب. */
const TTS_DAY_COOLDOWN_MS = 30 * 60_000;
/**
 * بعده Gemini بيتساب ويتجرب Azure — العميل مستني صوت جملة، مش دقايق. كان ١٥ ثانية، والجملة
 * الأولى كانت بتستنى ده كله قبل ما تتقال لما الكوتة تخلص.
 */
const TTS_POOL_BUDGET_MS = 8_000;

/** ترتيب المفاتيح لطلب واحد: من المؤشر ولفّ، والمرتاحين في الآخر (مش مستبعدين). */
export function ttsKeyOrder(count: number, pool: TtsPoolState, now: number): number[] {
  const start = count > 0 ? pool.cursor % count : 0;
  pool.cursor = count > 0 ? (start + 1) % count : 0;
  const order = Array.from({ length: count }, (_, i) => (start + i) % count);
  const ready = order.filter((k) => (pool.coolingUntil.get(k) ?? 0) <= now);
  const cooling = order.filter((k) => (pool.coolingUntil.get(k) ?? 0) > now);
  return [...ready, ...cooling];
}

/** جدول الأسامي المشترك (`_shared/zadVoice.ts`) — كلها صوت زاد. */
export const VOICE_IDS: Record<string, string> = PERSONA_VOICES;

export interface ValidVoiceRequest {
  text: string;
  voiceId: string;
  /** مشاعر الأداء — من `emotion` صريحة أو من `moment` (دوا اتفوّت، صباح الخير...)،
   *  وإلا بتتستنتج من النص. */
  emotion?: VoiceEmotion;
  /** بلد الحساب (zad_users.country) — السيرفر بيملاه، مش الجهاز. */
  country?: string | null;
  /** صوت زاد اللي العميل اختاره في «ملفي» (zad_customer_profile.zad_voice) — السيرفر بيملاه. */
  voice?: ZadVoiceGender;
  /**
   * الصوت اللي اتقال بيه أول مقطع في الرد: باقي المقاطع بتتقال بنفس المزوّد ونفس الموديل
   * (الجهاز بيرجّع X-Zad-Voice-Provider/Model). المقطع اللي يفشل بيتعاد على نفس الصوت، مش بيتحوّل —
   * الاحتياطي للرد الجاي بس (٢٠٢٦-١٢-٠٢: «الصوت بيتغيّر في نص الرد»).
   */
  lock?: VoiceLock;
}

/** Provider (and Gemini model) that spoke the first chunk of a reply. */
export interface VoiceLock {
  provider: "gemini" | "azure" | "groq";
  model?: string;
}

/** The lock a client sent back, or undefined when it is missing or names a model we do not run. */
export function parseVoiceLock(raw: unknown): VoiceLock | undefined {
  if (!raw || typeof raw !== "object") return undefined;
  const r = raw as Record<string, unknown>;
  if (r.provider === "azure" || r.provider === "groq") return { provider: r.provider };
  if (r.provider !== "gemini") return undefined;
  const known = new Set<string>([GEMINI_TTS_MODEL, ...GEMINI_TTS_CHAIN]);
  return typeof r.model === "string" && known.has(r.model) ? { provider: "gemini", model: r.model } : undefined;
}

/**
 * The sample rate Gemini says its PCM has («audio/L16;codec=pcm;rate=24000»). 24 kHz when the
 * mime type says nothing usable: that is what every response measured so far has been.
 */
export function pcmRateFromMime(mime: unknown): number {
  const m = typeof mime === "string" ? /rate\s*=\s*(\d{4,6})/i.exec(mime) : null;
  const rate = m ? Number(m[1]) : TTS_SAMPLE_RATE;
  return rate >= 8_000 && rate <= 48_000 ? rate : TTS_SAMPLE_RATE;
}

/** تعليمات لهجة اختيارية قادمة من جهاز العميل (مصري/سعودي/...) */
export interface VoiceDialectHint {
  text: string;
  voiceId: string;
  dialect?: string;
}

export function bearerToken(req: Request): string {
  const header = req.headers.get("Authorization") ?? "";
  return header.toLowerCase().startsWith("bearer ")
    ? header.slice(7).trim()
    : "";
}

export function validateVoicePayload(payload: unknown): ValidVoiceRequest | null {
  if (!payload || typeof payload !== "object") return null;
  const row = payload as Record<string, unknown>;
  const text = typeof row.text === "string" ? row.text.trim() : "";
  // صوت واحد (زاد): الـpersona اختياري، وأي قيمة — حتى من نسخة قديمة — بتطلع نفس الصوت.
  const voiceId = voiceForPersona(row.persona);
  if (!text || text.length > 1200) return null;
  const emotion = isVoiceEmotion(row.emotion)
    ? row.emotion
    : (typeof row.moment === "string" ? emotionForMoment(row.moment, text) : undefined);
  const lock = parseVoiceLock(row.voice_lock);
  return { text, voiceId, ...(emotion ? { emotion } : {}), ...(lock ? { lock } : {}) };
}

/** استخراج تعليمات اللهجة من الـ payload (اختياري — للتوافق مع الإصدارات القديمة). */
export function extractDialectHint(payload: unknown): string {
  if (!payload || typeof payload !== "object") return "";
  const d = (payload as Record<string, unknown>).dialect_instruction;
  return typeof d === "string" && d.length < 120 ? d.trim() : "";
}

/**
 * نداء Gemini TTS — يرجع PCM base64 داخل inlineData.
 * الأخطاء ترمي exception والـ caller (index.ts) بيرد 502 بشكل آمن.
 */
/**
 * مسبح مفاتيح TTS — نفس عقد callGeminiPool في index.ts بس للصوت.
 * بيجرّب كل مفتاح بالترتيب على الموديل الأساسي، ولو الموديل نفسه اترفض
 * (404=اتسحب / 400=اترفض) بيروح للموديل الاحتياطي بنفس المفتاح الحالي.
 * بيرجّع Response جاهز (PCM) أو JSON خطأ فيه محاولات بدون أي مادة مفتاح.
 */
/**
 * آخر موديل صوت نطق بنجاح. جمل الرد الواحد بتتولد كل جملة في طلب لوحدها، والسلسلة كانت بتبدأ من
 * أول موديل في كل جملة — فجملة تطلع من موديل وجملة من موديل تاني بصوت مختلف («صوتين في نفس الرد»،
 * المالك ٢٠٢٦-١٠-٠١). الموديل اللي نجح بيتجرب الأول في الجملة اللي بعدها.
 */
let lastGoodTtsModel: string | null = null;

/** ترتيب الموديلات للطلب ده: آخر واحد نجح الأول، والباقي بترتيبه. */
export function stickyModelOrder(models: string[], lastGood: string | null): string[] {
  return lastGood && models.includes(lastGood) ? [lastGood, ...models.filter((m) => m !== lastGood)] : models;
}

export async function requestGeminiVoiceWithPool(
  input: ValidVoiceRequest,
  apiKeys: string[],
  fetcher: typeof fetch = fetch,
  dialectInstruction = "",
  models: string[] = stickyModelOrder([...new Set([GEMINI_TTS_MODEL, ...GEMINI_TTS_CHAIN])], lastGoodTtsModel),
  pool: TtsPoolState = sharedTtsPool,
  now: () => number = Date.now,
  attemptTimeoutMs: number = ttsAttemptTimeoutMs(input.text),
): Promise<Response> {
  const attempts: Array<{ key_index: number; model: string; status: number | null }> = [];
  if (!apiKeys.length) {
    return new Response(JSON.stringify({ error: "voice_provider_unavailable", reason: "no_api_keys", attempts }), {
      status: 503, headers: { "Content-Type": "application/json" },
    });
  }
  // موديل رجّع 503 (زحمة على الموديل كله، مش المفتاح) مابيتجربش تاني بمفتاح تاني في نفس الطلب —
  // قبل كده كان بيلف بيه على كل المفاتيح، وده جزء من الـ٣٠-٦٠ ثانية اللي العميل بيستناها.
  const downModels = new Set<string>();
  const startedAt = now();
  const pairCooling = (ki: number, model: string) => (pool.pairCoolingUntil.get(`${ki}|${model}`) ?? 0) > startedAt;
  // كل مفتاح × كل موديل خلص كوتته قريب: ولا نداء — Azure على طول، في ملّي ثانية مش ١٥ ثانية.
  if (apiKeys.every((_, ki) => models.every((m) => pairCooling(ki, m)))) {
    return new Response(JSON.stringify({ error: "voice_provider_unavailable", reason: "pool_cooling", attempts }), {
      status: 503, headers: { "Content-Type": "application/json" },
    });
  }
  keys: for (const ki of ttsKeyOrder(apiKeys.length, pool, startedAt)) {
    const hung = (m: string) => Number((pool.hungUntil.get(m) ?? 0) > startedAt);
    for (const model of [...models].sort((a, b) => hung(a) - hung(b))) {
      if (downModels.has(model)) continue;
      if (pairCooling(ki, model)) continue;
      if (now() - startedAt > TTS_POOL_BUDGET_MS) {
        console.warn(`[CoreIntel] TTS pool over ${TTS_POOL_BUDGET_MS}ms, giving up on Gemini`);
        break keys;
      }
      try {
        const res = await requestGeminiVoice(input, apiKeys[ki], fetcher, dialectInstruction, model, attemptTimeoutMs);
        if (res.ok) {
          lastGoodTtsModel = model;
          const headers = new Headers(res.headers);
          headers.set("X-Zad-Voice-Model", model);
          return new Response(res.body, { status: res.status, headers });
        }
        attempts.push({ key_index: ki, model, status: res.status });
        // الكوتة لكل موديل: 429 على موديل = عداده خلص على المفتاح ده، والموديل اللي بعده ليه
        // عداد لوحده بنفس المفتاح. المفتاح بيرتاح في ترتيب الطلبات الجاية بس.
        if (res.status === 429) {
          pool.coolingUntil.set(ki, now() + TTS_COOLDOWN_MS);
          const body = await res.text().catch(() => "");
          const perDay = /per\s*day|perday/i.test(body);
          pool.pairCoolingUntil.set(`${ki}|${model}`, now() + (perDay ? TTS_DAY_COOLDOWN_MS : TTS_COOLDOWN_MS));
          continue;
        }
        if (res.status === 503) {
          downModels.add(model);
          continue;
        }
        // موديل مش موجود/مرفوض → جرّب الموديل التالي بنفس المفتاح
        if (res.status === 404 || res.status === 400) continue;
        // المفتاح نفسه ضغط/مرفوض/سيرفر → كمل للمفتاح التالي
        break;
      } catch (e) {
        attempts.push({ key_index: ki, model, status: null });
        if ((e as Error)?.name === "TimeoutError") {
          pool.hungUntil.set(model, now() + TTS_HUNG_MS);
          downModels.add(model);
        }
      }
    }
  }
  return new Response(
    JSON.stringify({ error: "voice_provider_unavailable", attempts }),
    { status: 502, headers: { "Content-Type": "application/json" } },
  );
}

/** The audio response a client plays: PCM plus who spoke it, with which model, at what rate. */
function spoken(body: ReadableStream<Uint8Array> | BodyInit | null, provider: "gemini" | "azure" | "groq", from?: Response): Response {
  return new Response(body, {
    status: 200,
    headers: {
      "Content-Type": "audio/pcm",
      "X-Zad-Voice-Provider": provider,
      "X-Zad-Voice-Model": provider !== "gemini" ? provider : from?.headers.get("X-Zad-Voice-Model") ?? GEMINI_TTS_MODEL,
      "X-Zad-Voice-Rate": from?.headers.get("X-Zad-Voice-Rate") ?? String(TTS_SAMPLE_RATE),
    },
  });
}

/**
 * Groq's Saudi voice on the whole key pool: the single GROQ_API_KEY this step used to get is not set
 * in production, so Gemini had no fallback at all. A spent or refused key hands over to the next one.
 * Orpheus is generative, so its clip goes through the same tail check as Gemini's.
 */
async function groqVoice(input: ValidVoiceRequest, keys: readonly string[], fetcher: typeof fetch) {
  let r = await groqSaudiPcm(input.text, input.voice ?? "female", keys[0], fetcher);
  for (const key of keys.slice(1)) {
    if (r.ok || !(r.status === 429 || accountRefused(r))) break;
    r = await groqSaudiPcm(input.text, input.voice ?? "female", key, fetcher);
  }
  if (!r.ok) return r;
  return { ok: true as const, value: await cutSpokenTail(new Uint8Array(r.value), input.text, undefined, fetcher) };
}

/**
 * A chunk of a reply whose first chunk already chose the voice: the same provider and model or
 * nothing. One more try on the same voice (the shared pool's cooling is ignored on that one — a
 * chunk that waits is better than a reply in two voices), then a 502 and the client decides. The
 * switch to another voice happens only for the NEXT reply, which carries no lock.
 */
async function requestLockedVoice(
  input: ValidVoiceRequest,
  lock: VoiceLock,
  geminiKeys: string[],
  azure: AzureSpeechConfig | null,
  fetcher: typeof fetch,
  dialectInstruction: string,
  freeAfterPaidKeys: string[],
  budgetGuard: VoiceBudgetGuard | null = null,
  groqKeys: readonly string[] = [],
): Promise<Response> {
  const attempts: unknown[] = [];
  let paidBudgetAllowed = true;
  if (lock.provider === "gemini" && geminiKeys.length > 0 && budgetGuard) {
    const decision = await authorizeGoogleSpend(budgetGuard.store, {
      bucket: "google_tts_paid",
      costUsd: budgetGuard.costUsd,
      adGate: budgetGuard.adGate,
    });
    if (!decision.allowed) {
      budgetGuard.onDenied?.("gemini_paid", decision);
      paidBudgetAllowed = false;
    }
  }
  for (let attempt = 0; attempt < 2; attempt++) {
    if (lock.provider === "groq") {
      if (!groqKeys.length) break;
      try {
        const r = await groqVoice(input, groqKeys, fetcher);
        if (r.ok) return spoken(r.value as unknown as BodyInit, "groq");
        attempts.push({ provider: "groq_saudi", status: r.status });
      } catch (_e) {
        attempts.push({ provider: "groq_saudi", status: null });
      }
      continue;
    }
    if (lock.provider === "azure") {
      if (!azure) break;
      try {
        const res = await requestAzureVoice(input, azure, fetcher);
        if (res.ok && res.body) return spoken(res.body, "azure");
        attempts.push({ provider: "azure", status: res.status });
        await res.body?.cancel();
      } catch (_e) {
        attempts.push({ provider: "azure", status: null });
      }
      continue;
    }
    const models = [lock.model ?? GEMINI_TTS_MODEL];
    const pool = attempt === 0 ? sharedTtsPool : freshTtsPool();
    for (const keys of [paidBudgetAllowed ? geminiKeys : [], freeAfterPaidKeys]) {
      if (!keys.length) continue;
      const res = await requestGeminiVoiceWithPool(input, keys, fetcher, dialectInstruction, models, pool);
      if (res.ok && res.body) return spoken(res.body, "gemini", res);
      try { attempts.push(...((await res.json())?.attempts ?? [])); } catch { /* non-json */ }
    }
  }
  console.error(`[CoreIntel] locked voice (${lock.provider}) failed twice; no provider switch mid-reply`);
  return new Response(JSON.stringify({ error: "voice_provider_unavailable", locked: true, attempts }), {
    status: 502, headers: { "Content-Type": "application/json" },
  });
}

/**
 * Gemini الأول (بمشاعره) — ولو المسبح كله وقع لأي سبب، Azure بصوت محايد بنفس فورمات PCM.
 * قبل كده سقوط كوتة Gemini = زاد ساكتة لحد تاني يوم. الرد فيه X-Zad-Voice-Provider
 * عشان اللوج يقيس الاحتياطي اشتغل كام مرة.
 */
export async function requestVoiceWithFallback(
  input: ValidVoiceRequest,
  geminiKeys: string[],
  azure: AzureSpeechConfig | null,
  fetcher: typeof fetch = fetch,
  dialectInstruction = "",
  preferAzure = false,
  /** بعد المدفوع وقبل Azure (المالك ١٢/١١): المشاعر بتفضل، لأن Azure صوته محايد. */
  freeAfterPaidKeys: string[] = [],
  chainStore: VoiceChainStore | null = null,
  groqKey: string | readonly string[] = "",
  budgetGuard: VoiceBudgetGuard | null = null,
): Promise<Response> {
  const groqKeys = [groqKey].flat().filter(Boolean);
  if (input.lock) return await requestLockedVoice(input, input.lock, geminiKeys, azure, fetcher, dialectInstruction, freeAfterPaidKeys, budgetGuard, groqKeys);
  // One chain (_shared/voiceChain.ts): providers that hit a quota/5xx sleep in Postgres, the next speaks.
  // preferAzure (unused today) only moves Azure first: سلمى مالهاش مشاعر.
  const attempts: unknown[] = [];
  const geminiStep = (id: string, keys: string[], pool?: TtsPoolState): ChainStep<Response> => ({
    id,
    run: async () => {
      const res = await requestGeminiVoiceWithPool(input, keys, fetcher, dialectInstruction, undefined, pool);
      if (res.ok && res.body) return { ok: true, value: spoken(res.body, "gemini", res) };
      let a: Array<{ status?: number | null }> = [];
      try { a = (await res.json())?.attempts ?? []; } catch { /* non-json */ }
      attempts.push(...a);
      return { ok: false, status: worstStatus(a.map((x) => x.status)) };
    },
  });
  const azureStep: ChainStep<Response> | null = azure ? {
    id: "azure",
    run: async () => {
      const res = await requestAzureVoice(input, azure, fetcher);
      if (res.ok && res.body) return { ok: true, value: spoken(res.body, "azure") };
      attempts.push({ provider: "azure", status: res.status });
      await res.body?.cancel();
      return { ok: false, status: res.status, retryAfterSec: Number(res.headers.get("Retry-After")) || undefined };
    },
  } : null;
  const groqStep: ChainStep<Response> | null = groqKeys.length ? {
    id: "groq_saudi",
    run: async () => {
      const r = await groqVoice(input, groqKeys, fetcher);
      if (r.ok) return { ok: true, value: spoken(r.value as unknown as BodyInit, "groq") };
      attempts.push({ provider: "groq_saudi", status: r.status, error: r.error });
      return r;
    },
  } : null;
  const steps: ChainStep<Response>[] = [
    ...(geminiKeys.length ? [geminiStep("gemini_paid", geminiKeys)] : []),
    ...(freeAfterPaidKeys.length ? [geminiStep("gemini_free", freeAfterPaidKeys, freeAfterPaidTtsPool)] : []),
  ];
  // Saudi accounts hear Groq's Saudi voice first; everyone else gets it after Gemini, before Azure.
  if (groqStep) countryCode(input.country ?? legacyDialectCountry(dialectInstruction)) === "SA" ? steps.unshift(groqStep) : steps.push(groqStep);
  if (azureStep) preferAzure ? steps.unshift(azureStep) : steps.push(azureStep);
  // `missed` says why each step stayed silent: resting, refused, timed out, or never set up.
  const missed = azure ? [] : ["azure:not_configured"];
  const hit = await runVoiceChain(steps, chainStore, Date.now, budgetGuard, missed);
  if (hit) {
    if (hit.id !== "gemini_paid") console.warn(`[CoreIntel] voice served by ${hit.id}; attempts=${JSON.stringify(attempts)} missed=${missed.join(" ")}`);
    return hit.value;
  }
  return new Response(
    JSON.stringify({ error: "voice_provider_unavailable", attempts, missed }),
    { status: 502, headers: { "Content-Type": "application/json" } },
  );
}

export async function requestGeminiVoice(
  input: ValidVoiceRequest,
  apiKey: string,
  fetcher: typeof fetch = fetch,
  dialectInstruction = "",
  model: string = GEMINI_TTS_MODEL,
  timeoutMs: number = ttsAttemptTimeoutMs(input.text),
): Promise<Response> {
  if (!apiKey) throw new Error("GEMINI_API_KEY is not configured");
  // البلد من الحساب هو المصدر. تلميح الجهاز القديم (مصري/سعودي بس) احتياطي لنسخ التطبيق
  // اللي لسه مابتبعتش emotion — وبرومبت الأداء نفسه في `_shared/zadVoice.ts` (نفس صوت
  // ومشاعر تليجرام والمكالمة).
  const country = input.country ?? legacyDialectCountry(dialectInstruction);
  const prompt = buildTtsPrompt({ text: input.text, emotion: input.emotion, country, voice: input.voice });
  const res = await fetcher(
    `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent`,
    {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        "x-goog-api-key": apiKey,
      },
      body: JSON.stringify({
        contents: [{
          parts: [{ text: prompt }],
        }],
        generationConfig: {
          responseModalities: ["AUDIO"],
          speechConfig: {
            voiceConfig: {
              prebuiltVoiceConfig: { voiceName: input.voiceId },
            },
          },
        },
      }),
      // مكانش فيه حد أصلاً: نداء معلّق كان بيسكّت زاد لحد ما المنصة نفسها تقطع.
      signal: AbortSignal.timeout(timeoutMs),
    },
  );
  if (!res.ok) return res;

  // استخراج الصوت من الرد وتحويله لـ PCM خام بنفس content-type القديم —
  // الكلاينت (ZadNaturalVoiceEngine) متعود audio/pcm فمايحتاجش أي تغيير.
  const data = await res.json();
  const parts = data?.candidates?.[0]?.content?.parts ?? [];
  const inline = parts.find((p: { inlineData?: { data?: string } }) => p.inlineData?.data);
  if (!inline?.inlineData?.data) {
    console.error("[CoreIntel] Gemini TTS returned no audio:", JSON.stringify(data).slice(0, 400));
    return new Response(JSON.stringify({ error: "no_audio_in_response" }), {
      status: 502,
      headers: { "Content-Type": "application/json" },
    });
  }
  // Gemini sometimes keeps speaking after the text (ttsTrim.ts): the tail goes before it is played.
  // What Whisper hears after the text goes first (ttsTail.ts), then the length guard.
  // The rate Gemini reports, not a hard-coded 24 kHz: every cut and the player's WAV header use it.
  const rate = pcmRateFromMime(inline.inlineData.mimeType);
  const raw = pcmFromAudio(Uint8Array.from(atob(inline.inlineData.data), (c) => c.charCodeAt(0)));
  const heard = await cutSpokenTail(raw, input.text, undefined, undefined, rate);
  const pcmBytes = trimRunawaySpeech(heard, input.text, rate);
  return new Response(pcmBytes, {
    status: 200,
    headers: { "Content-Type": "audio/pcm", "X-Zad-Voice-Rate": String(rate) },
  });
}

/** تلميح اللهجة اللي نسخ التطبيق القديمة بتبعته نص عربي → كود بلد. */
export function legacyDialectCountry(dialectInstruction: string): string | null {
  if (/مصري/.test(dialectInstruction)) return "EG";
  if (/سعودي/.test(dialectInstruction)) return "SA";
  return null;
}
