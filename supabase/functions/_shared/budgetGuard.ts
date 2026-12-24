// budgetGuard.ts — Single source of truth for Google credit budget caps, free-first routing,
// Rewarded Ad gating, Family Care exemptions, and fail-closed Postgres RPC spend reservation.
//
// Policy:
//   * Hard safety cap = $9.00 per calendar month (UTC); the database starts a new month by itself.
//   * 4 monthly buckets (sum = $9.00):
//       - google_llm_emergency (paid chat): $3.50
//       - google_maps_paid:                 $3.00
//       - google_pharmacy_paid:             $1.00
//       - google_tts_paid:                  $1.50
//   * Paid chat is also capped per household per month ($0.75, secret ZAD_HOUSEHOLD_LLM_CAP_USD);
//     test accounts (zad_is_test_account) never spend any bucket.
//   * Free-first path ALWAYS: 10 Gemini free keys + 10 Groq keys tried before any
//     google_llm_emergency spend.
//   * Paid Google features / paid LLM emergency require a Rewarded Ad gate for free-tier
//     users, WITH an explicit Family Care exemption (medicines, doses, health/care plans,
//     emergencies are NEVER blocked by the Rewarded Ad gate — though still bounded by the
//     hard $9.00 / per-bucket safety caps).
//   * Fail-closed on budget exhaustion, invalid inputs, or unavailable budget store
//     (graceful fallback to free/text/OSM; never crashes or leaks secrets/PII).

import { MAX_KEYS } from "./keyPool.ts";

export const GOOGLE_TOTAL_CREDIT_USD = 10.0;
export const GOOGLE_HARD_SAFETY_CAP_USD = 9.0;
export const GOOGLE_SAFETY_RESERVE_USD = 1.0;

export const FREE_GEMINI_KEY_TARGET = 10;
export const FREE_GROQ_KEY_TARGET = 10;

export type GoogleBudgetBucket =
  | "google_pharmacy_paid"
  | "google_maps_paid"
  | "google_tts_paid"
  | "google_llm_emergency";

export const GOOGLE_BUDGET_BUCKETS: readonly GoogleBudgetBucket[] = Object.freeze([
  "google_pharmacy_paid",
  "google_maps_paid",
  "google_tts_paid",
  "google_llm_emergency",
]);

export const GOOGLE_BUCKET_CAPS_USD: Readonly<Record<GoogleBudgetBucket, number>> = Object.freeze({
  google_pharmacy_paid: 1.0,
  google_maps_paid: 3.0,
  google_tts_paid: 1.5,
  google_llm_emergency: 3.5,
});

/** Conservative estimated USD cost per single paid call when caller does not specify a finer cost. */
export const GOOGLE_UNIT_COST_USD: Readonly<Record<GoogleBudgetBucket, number>> = Object.freeze({
  // Google Places Nearby Search Enterprise (pharmacy hours + phone): ~$35 / 1,000 requests
  google_pharmacy_paid: 0.035,
  // Google Places Nearby Search Pro/Basic (displayName + location): ~$32 / 1,000 requests
  google_maps_paid: 0.032,
  // Gemini TTS paid estimate per short spoken chunk
  google_tts_paid: 0.005,
  // Gemini Flash emergency paid LLM turn conservative estimate
  google_llm_emergency: 0.002,
});

const MICRO = 1_000_000;
const toMicro = (usd: number): number => Math.round(usd * MICRO);
const fromMicro = (micro: number): number => Math.round(micro) / MICRO;

/** Sum of all per-bucket caps in USD (must equal GOOGLE_HARD_SAFETY_CAP_USD = $9.00). */
export function totalBucketCapsUsd(): number {
  let sumMicro = 0;
  for (const b of GOOGLE_BUDGET_BUCKETS) sumMicro += toMicro(GOOGLE_BUCKET_CAPS_USD[b]);
  return fromMicro(sumMicro);
}

/** Whether a string is one of the 4 known Google paid budget buckets. */
export function isGoogleBudgetBucket(value: unknown): value is GoogleBudgetBucket {
  return typeof value === "string" && Object.prototype.hasOwnProperty.call(GOOGLE_BUCKET_CAPS_USD, value);
}

/** Conservative paid TTS cost estimate in USD from spoken character count. */
export function estimateTtsCostUsd(charCount: number): number {
  const chars = Number.isFinite(charCount) && charCount > 0 ? Math.min(charCount, 4000) : 100;
  // ~16 USD / 1M chars conservative ceiling, minimum $0.001 per call
  const est = Math.max(0.001, Math.ceil((chars / 1_000_000) * 16 * MICRO) / MICRO);
  return Math.min(est, GOOGLE_BUCKET_CAPS_USD.google_tts_paid);
}

/** Conservative paid emergency LLM cost estimate in USD from prompt size and max output tokens. */
export function estimateLlmCostUsd(inputChars = 4000, maxOutputTokens = 1500): number {
  const inTok = Math.max(200, Math.ceil((Number.isFinite(inputChars) ? Math.max(0, inputChars) : 4000) / 3));
  const outTok = Math.max(100, Number.isFinite(maxOutputTokens) && maxOutputTokens > 0 ? maxOutputTokens : 1500);
  // Conservative Gemini Flash paid pricing ($0.30/1M in, $2.50/1M out), minimum $0.0005 per turn
  const raw = (inTok * 0.30 + outTok * 2.50) / 1_000_000;
  const est = Math.max(0.0005, Math.ceil(raw * MICRO) / MICRO);
  return Math.min(est, GOOGLE_BUCKET_CAPS_USD.google_llm_emergency);
}

// ── Free-first LLM routing policy ───────────────────────────────────────────

type Env = (name: string) => string | undefined;

/**
 * Dedicated emergency paid Gemini key pool: ZAD_EMERGENCY_PAID_KEY_1..30,
 * ZAD_EMERGENCY_PAID_KEY, or ZAD_GOOGLE_EMERGENCY_KEY.
 * Strictly tried LAST — only after free Gemini keys and Groq keys are exhausted
 * AND authorized by budgetGuard (`google_llm_emergency`).
 */
export function emergencyPaidGeminiKeys(env: Env): string[] {
  const keys: string[] = [];
  for (let n = 1; n <= MAX_KEYS; n++) {
    const k = env(`ZAD_EMERGENCY_PAID_KEY_${n}`)?.trim();
    if (k) keys.push(k);
  }
  for (const name of ["ZAD_EMERGENCY_PAID_KEY", "ZAD_GOOGLE_EMERGENCY_KEY"]) {
    const k = env(name)?.trim();
    if (k) keys.push(k);
  }
  return [...new Set(keys)];
}

export type LlmRoutingStage = "gemini_free" | "groq_free" | "google_llm_emergency";

export interface LlmRoutingInput {
  freeGeminiKeys: readonly string[];
  groqKeys: readonly string[];
  emergencyPaidKeys: readonly string[];
  /** Strict paid-only privacy lane (e.g. glucose/insulin data prohibited on free pools). */
  strictPaidOnly?: boolean;
  /** Whether emergency paid lane is eligible (default true when keys exist). */
  allowEmergencyPaid?: boolean;
}

/**
 * Pure routing planner: ALWAYS orders free Gemini pool first, Groq pool second,
 * and `google_llm_emergency` strictly LAST (unless `strictPaidOnly` forbids free pools).
 */
export function planLlmRouting(input: LlmRoutingInput): LlmRoutingStage[] {
  const stages: LlmRoutingStage[] = [];
  if (!input.strictPaidOnly) {
    if (input.freeGeminiKeys.length > 0) stages.push("gemini_free");
    if (input.groqKeys.length > 0) stages.push("groq_free");
  }
  if (input.allowEmergencyPaid !== false && input.emergencyPaidKeys.length > 0) {
    stages.push("google_llm_emergency");
  }
  return stages;
}

export interface FreeFirstKeyStep {
  stage: LlmRoutingStage;
  keyIndex: number;
  key: string;
}

/**
 * Expands the full ordered key failover sequence: all free Gemini keys (e.g. 10) first,
 * then all Groq keys (e.g. 10), then emergency paid keys strictly last.
 */
export function freeFirstKeyPlan(input: LlmRoutingInput): FreeFirstKeyStep[] {
  const out: FreeFirstKeyStep[] = [];
  for (const stage of planLlmRouting(input)) {
    const pool = stage === "gemini_free"
      ? input.freeGeminiKeys
      : stage === "groq_free"
      ? input.groqKeys
      : input.emergencyPaidKeys;
    pool.forEach((key, keyIndex) => out.push({ stage, keyIndex, key }));
  }
  return out;
}

// ── Family Care exemption & Rewarded Ad gate ────────────────────────────────

export type FamilyCareReason =
  | "emergency"
  | "medicines"
  | "doses"
  | "health_care_plan"
  | "pharmacy_radar";

export interface FamilyCareContext {
  /** Explicit feature/moment/action tag (e.g. "pharmacy_radar", "dose_missed", "care_plan", "emergency"). */
  feature?: string | null;
  /** Explicit override when caller already classified this request as family care. */
  familyCare?: boolean;
  /** User text / alert text (checked locally with regex; never logged). */
  text?: string | null;
  /** Tool names invoked or explicitly forced for this turn (NOT the whole tool catalog). */
  tools?: readonly string[];
}

const FAMILY_CARE_FEATURES: Readonly<Record<string, FamilyCareReason>> = Object.freeze({
  emergency: "emergency",
  emergency_card: "emergency",
  emergency_alert: "emergency",
  pharmacy_radar: "pharmacy_radar",
  pharmacy_signal: "pharmacy_radar",
  pharmacy: "medicines",
  medicine: "medicines",
  medicines: "medicines",
  medicine_scan: "medicines",
  medicine_price: "medicines",
  prescription: "medicines",
  dose: "doses",
  doses: "doses",
  dose_reminder: "doses",
  dose_missed: "doses",
  dose_due: "doses",
  health: "health_care_plan",
  care_plan: "health_care_plan",
  care_plans: "health_care_plan",
  care_check: "health_care_plan",
  glucose: "health_care_plan",
  insulin: "health_care_plan",
  family_care: "health_care_plan",
});

const FAMILY_CARE_TOOLS: Readonly<Record<string, FamilyCareReason>> = Object.freeze({
  emergency_card: "emergency",
  log_pharmacy_dose: "doses",
  answer_dose_reminder: "doses",
  add_pharmacy_item: "medicines",
  update_pharmacy_item: "medicines",
  delete_pharmacy_item: "medicines",
  medicine_price: "medicines",
  record_care_check: "health_care_plan",
});

const EMERGENCY_TEXT_RE =
  /طوار[ئي]|إسعاف|اسعاف|مستشف[ىي]|حادث|حريق|ولعت|الحقني|الحقوني|نجد[ةه]|مغم[ىي]|اغم[ىي]|نزيف|بينزف|بيختنق|اختناق|تسمم|غاز|\b(?:emergency|ambulance|hospital|accident|fire|bleeding|unconscious|choking|poisoning|help me)\b|\bacil\b|ambulans|hastane|yangın|\bkaza\b/i;

const DOSES_TEXT_RE =
  /جرع[ةه]|جرعات|ميعاد\s*الدوا|موعد\s*الدواء|نس[يى]\s*الدوا|خد\s*الدوا|اخد\s*الدوا|أخد\s*الدوا|حباي[ةه]|اقراص|أقراص|\b(?:dose|doses|dosage|missed\s+dose|pill|pills|tablet|tablets)\b|\bdoz\b/i;

const MEDICINES_TEXT_RE =
  /دواء|دوا\b|أدوي[ةه]|ادوي[ةه]|صيدلي[ةه]|صيدليات|روشت[ةه]|مضاد\s*حيوي|مسكن|بنادول|باراسيتامول|كونكور|\b(?:medicine|medicines|medication|pharmacy|pharmacies|prescription|antibiotic)\b|\b(?:ilaç|ilac|eczane|reçete)\b/i;

const HEALTH_CARE_TEXT_RE =
  /سكر|أنسولين|انسولين|ضغط\s*الدم|ضغط[يه]|غد[ةه]|ربو|قلب|كل[ىي]|حساسي[ةه]|متابع[ةه]\s*صحي[ةه]|خط[ةه]\s*(?:رعاي[ةه]|علاج)|دكتور|طبيب|مريض|سخوني[ةه]|سخون[ةه]|حرارت[هي]|تعبان|\b(?:glucose|insulin|diabetes|blood\s+pressure|thyroid|asthma|allergy|care\s+plan|health\s+plan|doctor|fever|chronic\s+care|family\s+care)\b|\b(?:sağlık|saglik|doktor|şeker|seker|tansiyon)\b/i;

/**
 * Classifies whether a request qualifies for the Family Care exemption.
 * Medicines, doses, health/care plans, pharmacy radar, and emergencies are ALWAYS exempt
 * from the Rewarded Ad gate.
 */
export function classifyFamilyCare(ctx?: FamilyCareContext | null): {
  exempt: boolean;
  reason: FamilyCareReason | null;
} {
  if (!ctx) return { exempt: false, reason: null };

  const feat = typeof ctx.feature === "string" ? ctx.feature.trim().toLowerCase() : "";
  if (feat && feat in FAMILY_CARE_FEATURES) {
    return { exempt: true, reason: FAMILY_CARE_FEATURES[feat] };
  }

  for (const tool of ctx.tools ?? []) {
    const key = String(tool ?? "").trim().toLowerCase();
    if (key in FAMILY_CARE_TOOLS) {
      return { exempt: true, reason: FAMILY_CARE_TOOLS[key] };
    }
  }

  const text = typeof ctx.text === "string" ? ctx.text.trim() : "";
  if (text) {
    if (EMERGENCY_TEXT_RE.test(text)) return { exempt: true, reason: "emergency" };
    if (DOSES_TEXT_RE.test(text)) return { exempt: true, reason: "doses" };
    if (MEDICINES_TEXT_RE.test(text)) return { exempt: true, reason: "medicines" };
    if (HEALTH_CARE_TEXT_RE.test(text)) return { exempt: true, reason: "health_care_plan" };
  }

  if (ctx.familyCare === true) {
    return { exempt: true, reason: "health_care_plan" };
  }

  return { exempt: false, reason: null };
}

export function isFamilyCareExempt(ctx?: FamilyCareContext | null): boolean {
  return classifyFamilyCare(ctx).exempt;
}

export interface RewardedAdGateInput {
  /** User's tier ("free" | "starter" | "plus" | "pro" ...). Missing/unknown treated as "free". */
  tier?: string | null;
  /** Explicit flag for active paid subscription. */
  isPaidSubscriber?: boolean;
  /** Whether the free user has unlocked a Rewarded Ad credit/pass. */
  hasRewardedAdCredit?: boolean;
  /** Family care context (exempts free users from the Rewarded Ad gate). */
  familyCare?: FamilyCareContext | null;
}

export type AdGateDecision =
  | {
    allowed: true;
    reason: "paid_subscriber" | "rewarded_ad_unlocked" | "family_care_exempt";
    familyCareReason?: FamilyCareReason;
  }
  | {
    allowed: false;
    reason: "rewarded_ad_required";
  };

/**
 * Pure Rewarded Ad gate policy for paid Google features and paid emergency LLM.
 *   1. Active paid subscribers pass.
 *   2. Family Care requests (medicines, doses, health/care plans, pharmacy radar, emergencies)
 *      ALWAYS pass (never blocked by Rewarded Ad gate).
 *   3. Free-tier users with an active Rewarded Ad credit/pass pass.
 *   4. Otherwise: blocked with `rewarded_ad_required` (fail-closed).
 */
export function checkRewardedAdGate(input?: RewardedAdGateInput | null): AdGateDecision {
  if (!input) return { allowed: false, reason: "rewarded_ad_required" };

  const tier = typeof input.tier === "string" ? input.tier.trim().toLowerCase() : "free";
  if (input.isPaidSubscriber === true || (tier !== "" && tier !== "free")) {
    return { allowed: true, reason: "paid_subscriber" };
  }

  const care = classifyFamilyCare(input.familyCare);
  if (care.exempt) {
    return {
      allowed: true,
      reason: "family_care_exempt",
      familyCareReason: care.reason ?? "health_care_plan",
    };
  }

  if (input.hasRewardedAdCredit === true) {
    return { allowed: true, reason: "rewarded_ad_unlocked" };
  }

  return { allowed: false, reason: "rewarded_ad_required" };
}

export interface EntitlementRowLike {
  tier?: string | null;
  tier_expires_at?: string | null;
  ad_attempts_left?: number | null;
  ad_voice_left?: number | null;
  brain_session_expires_at?: string | null;
  media_pass_expires_at?: string | null;
}

/** Converts a `zad_entitlements` row into a `RewardedAdGateInput` without DB I/O. */
export function adGateFromEntitlementRow(
  row: EntitlementRowLike | null | undefined,
  familyCare?: FamilyCareContext | null,
  bucket?: GoogleBudgetBucket,
  nowMs: number = Date.now(),
): RewardedAdGateInput {
  if (!row) {
    return { tier: "free", isPaidSubscriber: false, hasRewardedAdCredit: false, familyCare };
  }
  const tier = typeof row.tier === "string" && row.tier.trim() ? row.tier.trim().toLowerCase() : "free";
  const tierValid = tier !== "free" && (!row.tier_expires_at || Date.parse(row.tier_expires_at) > nowMs);
  const brainSessionActive = Boolean(row.brain_session_expires_at && Date.parse(row.brain_session_expires_at) > nowMs);
  const mediaPassActive = Boolean(row.media_pass_expires_at && Date.parse(row.media_pass_expires_at) > nowMs);
  const adAttempts = Number(row.ad_attempts_left ?? 0);
  const adVoice = Number(row.ad_voice_left ?? 0);

  const hasRewardedAdCredit = brainSessionActive || mediaPassActive ||
    (bucket === "google_tts_paid" ? adVoice > 0 || adAttempts > 0 : adAttempts > 0);

  return {
    tier: tierValid ? tier : "free",
    isPaidSubscriber: tierValid,
    hasRewardedAdCredit,
    familyCare,
  };
}

// deno-lint-ignore no-explicit-any
export type BudgetSupabaseClient = { from: (table: string) => any; rpc: (fn: string, args?: any) => any };
// deno-lint-ignore no-explicit-any
export type BudgetRpcClient = { rpc: (fn: string, args?: any) => any };

/**
 * Loads a user's Rewarded Ad gate state from `zad_entitlements`.
 * Short-circuits with ZERO DB calls when `familyCare` already qualifies for exemption.
 * Fails closed (`tier: "free", hasRewardedAdCredit: false`) on missing userId or DB error.
 */
export async function loadUserAdGate(
  sb: BudgetSupabaseClient | null | undefined,
  userId: string | null | undefined,
  familyCare?: FamilyCareContext | null,
  bucket?: GoogleBudgetBucket,
): Promise<RewardedAdGateInput> {
  if (isFamilyCareExempt(familyCare)) {
    return { tier: "free", isPaidSubscriber: false, hasRewardedAdCredit: false, familyCare };
  }
  if (!sb || !userId) {
    return { tier: "free", isPaidSubscriber: false, hasRewardedAdCredit: false, familyCare };
  }
  try {
    const { data, error } = await sb
      .from("zad_entitlements")
      .select("tier,tier_expires_at,ad_attempts_left,ad_voice_left,brain_session_expires_at,media_pass_expires_at")
      .eq("user_id", userId)
      .maybeSingle();
    if (error) {
      console.warn("[budgetGuard] entitlement lookup failed; treating as free without ad credit");
      return { tier: "free", isPaidSubscriber: false, hasRewardedAdCredit: false, familyCare };
    }
    return adGateFromEntitlementRow(data as EntitlementRowLike | null, familyCare, bucket);
  } catch {
    console.warn("[budgetGuard] entitlement lookup threw; treating as free without ad credit");
    return { tier: "free", isPaidSubscriber: false, hasRewardedAdCredit: false, familyCare };
  }
}

// ── Budget Store & Fail-Closed Authorization ────────────────────────────────

export type BudgetGuardReason =
  | "ok"
  | "rewarded_ad_required"
  | "bucket_cap_exhausted"
  | "global_cap_exhausted"
  | "household_cap_exhausted"
  | "test_account"
  | "budget_store_unavailable"
  | "invalid_request"
  | "unknown_bucket";

export interface BudgetTakeOutcome {
  allowed: boolean;
  reason: BudgetGuardReason;
  bucketSpentUsd?: number;
  totalSpentUsd?: number;
}

export interface BudgetStore {
  take(
    bucket: GoogleBudgetBucket,
    costUsd: number,
    bucketCapUsd: number,
    globalCapUsd: number,
  ): Promise<BudgetTakeOutcome>;
}

export interface BudgetTakeRequest {
  bucket: GoogleBudgetBucket;
  costUsd?: number;
  adGate?: RewardedAdGateInput | null;
}

export interface BudgetGuardResult {
  allowed: boolean;
  reason: BudgetGuardReason;
  bucket: GoogleBudgetBucket;
  costUsd: number;
  bucketCapUsd: number;
  globalCapUsd: number;
  bucketSpentUsd?: number;
  totalSpentUsd?: number;
  adGateReason?: "paid_subscriber" | "rewarded_ad_unlocked" | "family_care_exempt" | "rewarded_ad_required";
  familyCareReason?: FamilyCareReason;
}

const VALID_REASONS = new Set<BudgetGuardReason>([
  "ok",
  "rewarded_ad_required",
  "bucket_cap_exhausted",
  "global_cap_exhausted",
  "household_cap_exhausted",
  "test_account",
  "budget_store_unavailable",
  "invalid_request",
  "unknown_bucket",
]);

function normalizeReason(raw: unknown): BudgetGuardReason {
  return typeof raw === "string" && VALID_REASONS.has(raw as BudgetGuardReason)
    ? (raw as BudgetGuardReason)
    : "budget_store_unavailable";
}

/**
 * A test account (address that cannot belong to a person; the rule lives in SQL, zad_is_test_account).
 * One indexed read. Any failure means "customer".
 */
export async function isTestAccount(sb: BudgetRpcClient, userId: string): Promise<boolean> {
  try {
    const { data, error } = await sb.rpc("zad_is_test_account", { p_user: userId });
    return !error && data === true;
  } catch {
    return false;
  }
}

/** ZAD_HOUSEHOLD_LLM_CAP_USD, or null for the database default ($0.75). */
export function householdLlmCapUsd(env: Env): number | null {
  const raw = env("ZAD_HOUSEHOLD_LLM_CAP_USD")?.trim();
  const usd = Number(raw);
  return raw && Number.isFinite(usd) && usd >= 0 ? usd : null;
}

/**
 * Postgres RPC-backed atomic budget store (`public.zad_google_budget_take`).
 * Strictly FAIL-CLOSED on any error, null client, exception, or malformed payload.
 * Never logs secrets, tokens, or PII.
 */
export function pgBudgetStore(sb: BudgetRpcClient | null | undefined, userId?: string | null): BudgetStore {
  return {
    async take(bucket, costUsd, bucketCapUsd, globalCapUsd): Promise<BudgetTakeOutcome> {
      if (!sb || typeof sb.rpc !== "function") {
        return { allowed: false, reason: "budget_store_unavailable" };
      }
      try {
        const { data, error } = await sb.rpc("zad_google_budget_take", {
          p_bucket: bucket,
          p_cost_usd: costUsd,
          p_bucket_cap_usd: bucketCapUsd,
          p_global_cap_usd: globalCapUsd,
          // Who is spending: the database refuses test accounts and holds the household cap.
          ...(userId ? { p_user: userId, p_household_cap_usd: householdLlmCapUsd((n) => Deno.env.get(n)) } : {}),
        });
        if (error || !data || typeof data !== "object") {
          console.warn(`[budgetGuard] zad_google_budget_take failed closed for ${bucket}`);
          return { allowed: false, reason: "budget_store_unavailable" };
        }
        const row = data as Record<string, unknown>;
        const allowed = row.allowed === true;
        const reason = allowed ? "ok" : normalizeReason(row.reason);
        const bucketSpentUsd = typeof row.bucket_spent_usd === "number"
          ? row.bucket_spent_usd
          : typeof row.bucket_spent_usd === "string" && Number.isFinite(Number(row.bucket_spent_usd))
          ? Number(row.bucket_spent_usd)
          : undefined;
        const totalSpentUsd = typeof row.total_spent_usd === "number"
          ? row.total_spent_usd
          : typeof row.total_spent_usd === "string" && Number.isFinite(Number(row.total_spent_usd))
          ? Number(row.total_spent_usd)
          : undefined;
        return { allowed, reason, bucketSpentUsd, totalSpentUsd };
      } catch {
        console.warn(`[budgetGuard] zad_google_budget_take threw; failing closed for ${bucket}`);
        return { allowed: false, reason: "budget_store_unavailable" };
      }
    },
  };
}

export interface MemoryBudgetSnapshot {
  totalSpentUsd: number;
  globalCapUsd: number;
  buckets: Record<GoogleBudgetBucket, { spentUsd: number; capUsd: number; remainingUsd: number; calls: number }>;
}

/**
 * In-memory atomic budget store using exact micro-USD integer arithmetic.
 * Enforces both per-bucket caps and the $9.00 global cap.
 */
export function memoryBudgetStore(
  initialSpent: Partial<Record<GoogleBudgetBucket, number>> = {},
  caps: Partial<Record<GoogleBudgetBucket, number>> = {},
  globalCapUsd = GOOGLE_HARD_SAFETY_CAP_USD,
): BudgetStore & { snapshot(): MemoryBudgetSnapshot } {
  const effectiveGlobalMicro = Math.min(toMicro(globalCapUsd), toMicro(GOOGLE_HARD_SAFETY_CAP_USD));
  const spentMicro: Record<GoogleBudgetBucket, number> = {
    google_pharmacy_paid: toMicro(initialSpent.google_pharmacy_paid ?? 0),
    google_maps_paid: toMicro(initialSpent.google_maps_paid ?? 0),
    google_tts_paid: toMicro(initialSpent.google_tts_paid ?? 0),
    google_llm_emergency: toMicro(initialSpent.google_llm_emergency ?? 0),
  };
  const capMicro: Record<GoogleBudgetBucket, number> = {
    google_pharmacy_paid: Math.min(toMicro(caps.google_pharmacy_paid ?? GOOGLE_BUCKET_CAPS_USD.google_pharmacy_paid), toMicro(GOOGLE_BUCKET_CAPS_USD.google_pharmacy_paid)),
    google_maps_paid: Math.min(toMicro(caps.google_maps_paid ?? GOOGLE_BUCKET_CAPS_USD.google_maps_paid), toMicro(GOOGLE_BUCKET_CAPS_USD.google_maps_paid)),
    google_tts_paid: Math.min(toMicro(caps.google_tts_paid ?? GOOGLE_BUCKET_CAPS_USD.google_tts_paid), toMicro(GOOGLE_BUCKET_CAPS_USD.google_tts_paid)),
    google_llm_emergency: Math.min(toMicro(caps.google_llm_emergency ?? GOOGLE_BUCKET_CAPS_USD.google_llm_emergency), toMicro(GOOGLE_BUCKET_CAPS_USD.google_llm_emergency)),
  };
  const calls: Record<GoogleBudgetBucket, number> = {
    google_pharmacy_paid: 0,
    google_maps_paid: 0,
    google_tts_paid: 0,
    google_llm_emergency: 0,
  };

  const totalMicro = () =>
    GOOGLE_BUDGET_BUCKETS.reduce((acc, b) => acc + spentMicro[b], 0);

  return {
    take(bucket, costUsd, reqBucketCapUsd, reqGlobalCapUsd): Promise<BudgetTakeOutcome> {
      if (!isGoogleBudgetBucket(bucket)) {
        return Promise.resolve({ allowed: false, reason: "unknown_bucket" });
      }
      if (!Number.isFinite(costUsd) || costUsd <= 0) {
        return Promise.resolve({ allowed: false, reason: "invalid_request" });
      }
      const costMicro = toMicro(costUsd);
      if (costMicro <= 0) {
        return Promise.resolve({ allowed: false, reason: "invalid_request" });
      }
      const bucketLimit = Math.min(capMicro[bucket], toMicro(reqBucketCapUsd));
      const globalLimit = Math.min(effectiveGlobalMicro, toMicro(reqGlobalCapUsd));
      const curBucket = spentMicro[bucket];
      const curTotal = totalMicro();

      if (bucketLimit <= 0 || curBucket + costMicro > bucketLimit) {
        return Promise.resolve({
          allowed: false,
          reason: "bucket_cap_exhausted",
          bucketSpentUsd: fromMicro(curBucket),
          totalSpentUsd: fromMicro(curTotal),
        });
      }
      if (globalLimit <= 0 || curTotal + costMicro > globalLimit) {
        return Promise.resolve({
          allowed: false,
          reason: "global_cap_exhausted",
          bucketSpentUsd: fromMicro(curBucket),
          totalSpentUsd: fromMicro(curTotal),
        });
      }

      spentMicro[bucket] = curBucket + costMicro;
      calls[bucket] += 1;
      return Promise.resolve({
        allowed: true,
        reason: "ok",
        bucketSpentUsd: fromMicro(spentMicro[bucket]),
        totalSpentUsd: fromMicro(curTotal + costMicro),
      });
    },
    snapshot(): MemoryBudgetSnapshot {
      const buckets = {} as MemoryBudgetSnapshot["buckets"];
      for (const b of GOOGLE_BUDGET_BUCKETS) {
        buckets[b] = {
          spentUsd: fromMicro(spentMicro[b]),
          capUsd: fromMicro(capMicro[b]),
          remainingUsd: fromMicro(Math.max(0, capMicro[b] - spentMicro[b])),
          calls: calls[b],
        };
      }
      return {
        totalSpentUsd: fromMicro(totalMicro()),
        globalCapUsd: fromMicro(effectiveGlobalMicro),
        buckets,
      };
    },
  };
}

/**
 * Authorizes a paid Google API call:
 *   1. Validates bucket and positive finite cost (fail-closed).
 *   2. Enforces Rewarded Ad gate when `req.adGate` is provided (with Family Care exemption)
 *      BEFORE touching the budget store.
 *   3. Reserves spend atomically against BOTH the per-bucket cap AND the $9.00 global cap.
 *   4. Fails closed if the budget store is missing, errors, throws, or denies.
 */
export async function authorizeGoogleSpend(
  store: BudgetStore | null | undefined,
  req: BudgetTakeRequest,
): Promise<BudgetGuardResult> {
  if (!isGoogleBudgetBucket(req?.bucket)) {
    return {
      allowed: false,
      reason: "unknown_bucket",
      bucket: (req?.bucket ?? "google_llm_emergency") as GoogleBudgetBucket,
      costUsd: 0,
      bucketCapUsd: 0,
      globalCapUsd: GOOGLE_HARD_SAFETY_CAP_USD,
    };
  }
  const bucket = req.bucket;
  const bucketCapUsd = GOOGLE_BUCKET_CAPS_USD[bucket];
  const costUsd = req.costUsd ?? GOOGLE_UNIT_COST_USD[bucket];
  if (!Number.isFinite(costUsd) || costUsd <= 0) {
    return {
      allowed: false,
      reason: "invalid_request",
      bucket,
      costUsd: 0,
      bucketCapUsd,
      globalCapUsd: GOOGLE_HARD_SAFETY_CAP_USD,
    };
  }

  let adGateReason: BudgetGuardResult["adGateReason"];
  let familyCareReason: FamilyCareReason | undefined;
  if (req.adGate !== undefined) {
    const ad = checkRewardedAdGate(req.adGate);
    adGateReason = ad.reason;
    if (ad.allowed && ad.familyCareReason) familyCareReason = ad.familyCareReason;
    if (!ad.allowed) {
      return {
        allowed: false,
        reason: "rewarded_ad_required",
        bucket,
        costUsd,
        bucketCapUsd,
        globalCapUsd: GOOGLE_HARD_SAFETY_CAP_USD,
        adGateReason,
      };
    }
  }

  if (!store) {
    return {
      allowed: false,
      reason: "budget_store_unavailable",
      bucket,
      costUsd,
      bucketCapUsd,
      globalCapUsd: GOOGLE_HARD_SAFETY_CAP_USD,
      adGateReason,
      familyCareReason,
    };
  }

  try {
    const taken = await store.take(bucket, costUsd, bucketCapUsd, GOOGLE_HARD_SAFETY_CAP_USD);
    if (!taken || taken.allowed !== true) {
      return {
        allowed: false,
        reason: taken ? normalizeReason(taken.reason) : "budget_store_unavailable",
        bucket,
        costUsd,
        bucketCapUsd,
        globalCapUsd: GOOGLE_HARD_SAFETY_CAP_USD,
        bucketSpentUsd: taken?.bucketSpentUsd,
        totalSpentUsd: taken?.totalSpentUsd,
        adGateReason,
        familyCareReason,
      };
    }
    return {
      allowed: true,
      reason: "ok",
      bucket,
      costUsd,
      bucketCapUsd,
      globalCapUsd: GOOGLE_HARD_SAFETY_CAP_USD,
      bucketSpentUsd: taken.bucketSpentUsd,
      totalSpentUsd: taken.totalSpentUsd,
      adGateReason,
      familyCareReason,
    };
  } catch {
    return {
      allowed: false,
      reason: "budget_store_unavailable",
      bucket,
      costUsd,
      bucketCapUsd,
      globalCapUsd: GOOGLE_HARD_SAFETY_CAP_USD,
      adGateReason,
      familyCareReason,
    };
  }
}
