// 6.2: SSV-Only Rewarded Ad Policy & Mandatory Ad Disclosure (behind `ZAD_SSV_ONLY_ADS`, default OFF).
//
// Enforces:
//   1. Ads shown ONLY when needed (quota exhausted, recharge not ready, non-subscriber,
//      not routine spend logging, not Family Care / Medication Safety, not minor).
//   2. Mandatory explicit disclosure metadata on every ad ("إعلان" / "Ad" / "Reklam").
//   3. Server-Side Verification (SSV) proof required for rewarded ad grants when
//      `ZAD_SSV_ONLY_ADS` is ON — rejects unverified client-claimed rewards.
//   4. Preserves Zad monetization invariants:
//      - Routine Spend Logging: 100% free & unmetered
//      - 5-Hour Dynamic Recharge: +5 free AI messages every 5 hours
//      - Rewarded Ad Battery (3 Ads): 3 rewarded ads grant +5 instant AI messages & 12h session
//      - Official AdMob IDs: App `ca-app-pub-4433736715872551~7866252380`,
//        Rewarded Unit `ca-app-pub-4433736715872551/5974535887` (`5974535887`).

import { classifyFamilyCare, type FamilyCareContext } from "./budgetGuard.ts";
import { isRoutineSpendLogging } from "./usageLimits.ts";

export type Env = (name: string) => string | undefined;
const denoEnv: Env = (n) => Deno.env.get(n);

export const SSV_ONLY_ADS_FLAG = "ZAD_SSV_ONLY_ADS";

// Preserved monetization & AdMob invariants
export const ADMOB_APP_ID = "ca-app-pub-4433736715872551~7866252380";
export const ADMOB_REWARDED_UNIT_ID = "ca-app-pub-4433736715872551/5974535887";
export const ADMOB_REWARDED_UNIT_NUMERIC = "5974535887";

export const RECHARGE_INTERVAL_HOURS = 5;
export const RECHARGE_INTERVAL_MS = RECHARGE_INTERVAL_HOURS * 60 * 60 * 1000;
export const FREE_RECHARGE_MESSAGES = 5;

export const REWARDED_AD_BATTERY_ADS_REQUIRED = 3;
export const REWARDED_AD_BATTERY_BONUS_MESSAGES = 5;
export const REWARDED_AD_BATTERY_SESSION_HOURS = 12;
export const REWARDED_AD_BATTERY_SESSION_MS = REWARDED_AD_BATTERY_SESSION_HOURS * 60 * 60 * 1000;

export const SSV_MAX_TIMESTAMP_AGE_MS = 60 * 60 * 1000; // 60 minutes
export const SSV_MAX_FUTURE_SKEW_MS = 5 * 60 * 1000; // 5 minutes

export type AdLanguage = "ar" | "en" | "tr";

export interface AdDisclosure {
  isAd: true;
  sponsored: true;
  language: AdLanguage;
  badge: "إعلان" | "Ad" | "Reklam";
  label: string;
}

const AD_DISCLOSURES: Readonly<Record<AdLanguage, AdDisclosure>> = Object.freeze({
  ar: {
    isAd: true,
    sponsored: true,
    language: "ar",
    badge: "إعلان",
    label: "إعلان — شاهد 3 إعلانات مكافأة اختيارية لشحن +5 رسائل وجلسة 12 ساعة",
  },
  en: {
    isAd: true,
    sponsored: true,
    language: "en",
    badge: "Ad",
    label: "Ad — watch 3 optional rewarded ads for +5 instant messages and a 12-hour session",
  },
  tr: {
    isAd: true,
    sponsored: true,
    language: "tr",
    badge: "Reklam",
    label: "Reklam — +5 anlık mesaj ve 12 saatlik oturum için isteğe bağlı 3 ödüllü reklam izleyin",
  },
});

/** Flag is OFF by default; enabled only when explicitly set to "1" or "true". */
export function ssvOnlyAdsEnabled(env: Env = denoEnv): boolean {
  const raw = (env(SSV_ONLY_ADS_FLAG) ?? "").trim().toLowerCase();
  return raw === "1" || raw === "true";
}

export function normalizeAdLanguage(lang?: string | null): AdLanguage {
  const raw = String(lang ?? "").trim().toLowerCase();
  if (raw.startsWith("en")) return "en";
  if (raw.startsWith("tr")) return "tr";
  return "ar";
}

/** Returns mandatory explicit Ad disclosure metadata ("إعلان" / "Ad" / "Reklam"). */
export function buildAdDisclosure(language?: string | null): AdDisclosure {
  return AD_DISCLOSURES[normalizeAdLanguage(language)];
}

/** Parses allowed rewarded ad unit IDs (accepts full ca-app-pub-.../1234 or numeric suffix). */
export function allowedRewardedUnits(env: Env = denoEnv): string[] {
  const raw = (env("ZAD_ADMOB_REWARDED_UNITS") ?? "").trim();
  if (!raw) return [ADMOB_REWARDED_UNIT_NUMERIC];
  const parsed = raw
    .split(",")
    .map((s) => s.trim())
    .map((s) => (s.includes("/") ? s.split("/").pop() ?? "" : s))
    .filter((s) => /^\d{6,20}$/.test(s));
  return parsed.length > 0 ? [...new Set(parsed)] : [ADMOB_REWARDED_UNIT_NUMERIC];
}

export function normalizeAdUnitId(adUnit?: string | null): string | null {
  if (typeof adUnit !== "string") return null;
  const trimmed = adUnit.trim();
  if (!trimmed) return null;
  const numeric = trimmed.includes("/") ? trimmed.split("/").pop() ?? "" : trimmed;
  return /^\d{6,20}$/.test(numeric) ? numeric : null;
}

// ── 5-Hour Dynamic Recharge & 3-Ad Battery ──────────────────────────────────

export interface RechargeState {
  messagesAvailable: number;
  recharged: boolean;
  cycleResetAtMs: number;
}

/**
 * Preserves the 5-hour dynamic recharge invariant:
 * Free users refill 5 AI chat messages every 5 hours (`cycle_reset_at = now() + 5 hours`).
 */
export function computeDynamicRecharge(
  currentMessages: number,
  cycleResetAtMs: number | null | undefined,
  nowMs = Date.now(),
): RechargeState {
  const safeMsgs = Number.isFinite(currentMessages) && currentMessages > 0
    ? Math.floor(currentMessages)
    : 0;
  const resetAt = typeof cycleResetAtMs === "number" && Number.isFinite(cycleResetAtMs)
    ? cycleResetAtMs
    : 0;

  if (resetAt <= 0 || nowMs >= resetAt) {
    return {
      messagesAvailable: Math.max(safeMsgs, FREE_RECHARGE_MESSAGES),
      recharged: true,
      cycleResetAtMs: nowMs + RECHARGE_INTERVAL_MS,
    };
  }

  return {
    messagesAvailable: safeMsgs,
    recharged: false,
    cycleResetAtMs: resetAt,
  };
}

export interface BatteryProgress {
  adsWatched: number;
  adsRequired: typeof REWARDED_AD_BATTERY_ADS_REQUIRED;
  adsRemaining: number;
  sessionUnlocked: boolean;
  bonusMessagesGranted: number;
  sessionExpiresAtMs: number | null;
}

/**
 * Preserves the 3-Ad Rewarded Battery invariant:
 * 3 verified rewarded video ads grant +5 instant AI messages and a 12-hour Zad Brain session.
 */
export function advanceRewardedBattery(
  currentAdsWatched: number,
  nowMs = Date.now(),
): BatteryProgress {
  const safePrior = Number.isFinite(currentAdsWatched) && currentAdsWatched > 0
    ? Math.floor(currentAdsWatched) % REWARDED_AD_BATTERY_ADS_REQUIRED
    : 0;
  const nextCount = safePrior + 1;
  if (nextCount >= REWARDED_AD_BATTERY_ADS_REQUIRED) {
    return {
      adsWatched: REWARDED_AD_BATTERY_ADS_REQUIRED,
      adsRequired: REWARDED_AD_BATTERY_ADS_REQUIRED,
      adsRemaining: 0,
      sessionUnlocked: true,
      bonusMessagesGranted: REWARDED_AD_BATTERY_BONUS_MESSAGES,
      sessionExpiresAtMs: nowMs + REWARDED_AD_BATTERY_SESSION_MS,
    };
  }
  return {
    adsWatched: nextCount,
    adsRequired: REWARDED_AD_BATTERY_ADS_REQUIRED,
    adsRemaining: REWARDED_AD_BATTERY_ADS_REQUIRED - nextCount,
    sessionUnlocked: false,
    bonusMessagesGranted: 0,
    sessionExpiresAtMs: null,
  };
}

// ── "Ads Only When Needed" Placement Gate ───────────────────────────────────

export interface AdPlacementInput {
  isPaidSubscriber?: boolean;
  isMinor?: boolean;
  remainingFreeMessages: number;
  cycleResetAtMs?: number | null;
  batterySessionExpiresAtMs?: number | null;
  adsWatchedInCycle?: number;
  context?: (FamilyCareContext & { routineSpendLogging?: boolean }) | null;
  language?: string | null;
  nowMs?: number;
}

export type AdPlacementReason =
  | "paid_subscriber"
  | "minor_ad_blocked"
  | "routine_spend_free"
  | "family_care_exempt"
  | "battery_session_active"
  | "recharge_ready"
  | "balance_available"
  | "quota_exhausted";

export interface AdPlacementDecision {
  showAd: boolean;
  reason: AdPlacementReason;
  disclosure: AdDisclosure | null;
  adUnitId: string | null;
  battery: {
    adsWatched: number;
    adsRequired: typeof REWARDED_AD_BATTERY_ADS_REQUIRED;
    bonusMessages: typeof REWARDED_AD_BATTERY_BONUS_MESSAGES;
    sessionHours: typeof REWARDED_AD_BATTERY_SESSION_HOURS;
  } | null;
  nextRechargeAtMs: number | null;
}

/**
 * Determines whether a rewarded ad offer should be presented.
 * Enforces "ads only when needed" + mandatory "إعلان"/"Ad" disclosure whenever shown.
 */
export function evaluateAdPlacement(input: AdPlacementInput): AdPlacementDecision {
  const nowMs = input.nowMs ?? Date.now();

  if (input.isPaidSubscriber === true) {
    return { showAd: false, reason: "paid_subscriber", disclosure: null, adUnitId: null, battery: null, nextRechargeAtMs: null };
  }
  if (input.isMinor === true) {
    return { showAd: false, reason: "minor_ad_blocked", disclosure: null, adUnitId: null, battery: null, nextRechargeAtMs: null };
  }
  if (isRoutineSpendLogging(input.context)) {
    return { showAd: false, reason: "routine_spend_free", disclosure: null, adUnitId: null, battery: null, nextRechargeAtMs: null };
  }
  if (classifyFamilyCare(input.context).exempt) {
    return { showAd: false, reason: "family_care_exempt", disclosure: null, adUnitId: null, battery: null, nextRechargeAtMs: null };
  }
  if (
    typeof input.batterySessionExpiresAtMs === "number" &&
    Number.isFinite(input.batterySessionExpiresAtMs) &&
    input.batterySessionExpiresAtMs > nowMs
  ) {
    return { showAd: false, reason: "battery_session_active", disclosure: null, adUnitId: null, battery: null, nextRechargeAtMs: null };
  }

  const recharge = computeDynamicRecharge(input.remainingFreeMessages, input.cycleResetAtMs, nowMs);
  if (recharge.recharged) {
    return {
      showAd: false,
      reason: "recharge_ready",
      disclosure: null,
      adUnitId: null,
      battery: null,
      nextRechargeAtMs: recharge.cycleResetAtMs,
    };
  }
  if (recharge.messagesAvailable > 0) {
    return {
      showAd: false,
      reason: "balance_available",
      disclosure: null,
      adUnitId: null,
      battery: null,
      nextRechargeAtMs: recharge.cycleResetAtMs,
    };
  }

  const adsWatched = Number.isFinite(input.adsWatchedInCycle) && (input.adsWatchedInCycle ?? 0) > 0
    ? Math.floor(input.adsWatchedInCycle!) % REWARDED_AD_BATTERY_ADS_REQUIRED
    : 0;

  return {
    showAd: true,
    reason: "quota_exhausted",
    disclosure: buildAdDisclosure(input.language),
    adUnitId: ADMOB_REWARDED_UNIT_ID,
    battery: {
      adsWatched,
      adsRequired: REWARDED_AD_BATTERY_ADS_REQUIRED,
      bonusMessages: REWARDED_AD_BATTERY_BONUS_MESSAGES,
      sessionHours: REWARDED_AD_BATTERY_SESSION_HOURS,
    },
    nextRechargeAtMs: recharge.cycleResetAtMs,
  };
}

// ── Server-Side Verification (SSV) Reward Claim Enforcement ─────────────────

export interface SsvReceiptProof {
  transactionId: string;
  userId: string;
  adUnit: string;
  /** True only when AdMob ECDSA signature was cryptographically verified server-side. */
  signatureVerified: boolean;
  /** True only when receipt was recorded / persisted by the server callback (`admob-ssv`). */
  verifiedByServer: boolean;
  timestampMs: number;
  rewardAmount?: number | null;
}

export interface RewardClaimInput {
  claimSource: "client" | "server_ssv";
  userId: string;
  ssvProof?: SsvReceiptProof | null;
  currentAdsWatched?: number;
  language?: string | null;
  seenTransactionIds?: ReadonlySet<string>;
  nowMs?: number;
  flagEnabled?: boolean;
  env?: Env;
}

export type RewardClaimRejectReason =
  | "client_claim_rejected_ssv_required"
  | "missing_ssv_proof"
  | "invalid_transaction_id"
  | "unverified_ssv_signature"
  | "ssv_user_mismatch"
  | "unrecognized_ad_unit"
  | "stale_ssv_timestamp"
  | "duplicate_transaction";

export interface RewardClaimVerdict {
  granted: boolean;
  enforced: boolean;
  reason: "ok_ssv_verified" | "legacy_client_allowed" | RewardClaimRejectReason;
  disclosure: AdDisclosure;
  battery: BatteryProgress | null;
  /** Non-sensitive short transaction reference (never logs raw tokens/PII). */
  receiptRef: string | null;
}

const TX_ID_RE = /^[A-Za-z0-9._:-]{6,128}$/;

/**
 * Enforces SSV-only rewarded ad policy.
 * - When `ZAD_SSV_ONLY_ADS` is ON: strictly rejects client-claimed rewards without verified SSV proof.
 * - Always validates SSV receipt integrity (signature, server origin, user binding, ad unit,
 *   freshness, replay protection) whenever an SSV proof is presented.
 * - Always attaches mandatory `"إعلان"` / `"Ad"` disclosure metadata.
 */
export function verifySsvRewardClaim(input: RewardClaimInput): RewardClaimVerdict {
  const env = input.env ?? denoEnv;
  const enforced = input.flagEnabled !== undefined
    ? Boolean(input.flagEnabled)
    : ssvOnlyAdsEnabled(env);
  const disclosure = buildAdDisclosure(input.language);
  const nowMs = input.nowMs ?? Date.now();

  if (input.claimSource === "client" && !input.ssvProof) {
    if (enforced) {
      return {
        granted: false,
        enforced: true,
        reason: "client_claim_rejected_ssv_required",
        disclosure,
        battery: null,
        receiptRef: null,
      };
    }
    return {
      granted: true,
      enforced: false,
      reason: "legacy_client_allowed",
      disclosure,
      battery: advanceRewardedBattery(input.currentAdsWatched ?? 0, nowMs),
      receiptRef: null,
    };
  }

  const proof = input.ssvProof;
  if (!proof) {
    return {
      granted: false,
      enforced,
      reason: "missing_ssv_proof",
      disclosure,
      battery: null,
      receiptRef: null,
    };
  }

  const txId = typeof proof.transactionId === "string" ? proof.transactionId.trim() : "";
  if (!TX_ID_RE.test(txId)) {
    return {
      granted: false,
      enforced,
      reason: "invalid_transaction_id",
      disclosure,
      battery: null,
      receiptRef: null,
    };
  }

  if (proof.signatureVerified !== true || proof.verifiedByServer !== true) {
    return {
      granted: false,
      enforced,
      reason: "unverified_ssv_signature",
      disclosure,
      battery: null,
      receiptRef: null,
    };
  }

  if (
    !input.userId ||
    !proof.userId ||
    proof.userId.trim().toLowerCase() !== input.userId.trim().toLowerCase()
  ) {
    return {
      granted: false,
      enforced,
      reason: "ssv_user_mismatch",
      disclosure,
      battery: null,
      receiptRef: null,
    };
  }

  const unitNumeric = normalizeAdUnitId(proof.adUnit);
  const allowedUnits = allowedRewardedUnits(env);
  if (!unitNumeric || !allowedUnits.includes(unitNumeric)) {
    return {
      granted: false,
      enforced,
      reason: "unrecognized_ad_unit",
      disclosure,
      battery: null,
      receiptRef: null,
    };
  }

  if (
    !Number.isFinite(proof.timestampMs) ||
    proof.timestampMs > nowMs + SSV_MAX_FUTURE_SKEW_MS ||
    nowMs - proof.timestampMs > SSV_MAX_TIMESTAMP_AGE_MS
  ) {
    return {
      granted: false,
      enforced,
      reason: "stale_ssv_timestamp",
      disclosure,
      battery: null,
      receiptRef: null,
    };
  }

  if (input.seenTransactionIds?.has(txId)) {
    return {
      granted: false,
      enforced,
      reason: "duplicate_transaction",
      disclosure,
      battery: null,
      receiptRef: txId.slice(0, 12),
    };
  }

  return {
    granted: true,
    enforced,
    reason: "ok_ssv_verified",
    disclosure,
    battery: advanceRewardedBattery(input.currentAdsWatched ?? 0, nowMs),
    receiptRef: txId.slice(0, 12),
  };
}

/** `show:false` = leave the ad invitation out; `badge` = the disclosure that must lead it. null = flag off. */
export type AdInvitation = { show: boolean; badge: string | null };

/** 6.2 behind ZAD_SSV_ONLY_ADS (off = null = today's text and fields, untouched). Ad only for an adult, outside family care. */
export function adInvitation(
  isChild: boolean,
  text: string,
  language?: string | null,
  env?: (n: string) => string | undefined,
): AdInvitation | null {
  if (!ssvOnlyAdsEnabled(env)) return null;
  if (isChild || classifyFamilyCare({ text }).exempt) return { show: false, badge: null };
  return { show: true, badge: buildAdDisclosure(language).badge };
}
