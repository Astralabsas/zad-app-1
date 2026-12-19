import { assertEquals } from "jsr:@std/assert@1";
import {
  ADMOB_APP_ID,
  ADMOB_REWARDED_UNIT_ID,
  ADMOB_REWARDED_UNIT_NUMERIC,
  advanceRewardedBattery,
  buildAdDisclosure,
  computeDynamicRecharge,
  evaluateAdPlacement,
  FREE_RECHARGE_MESSAGES,
  RECHARGE_INTERVAL_HOURS,
  RECHARGE_INTERVAL_MS,
  REWARDED_AD_BATTERY_ADS_REQUIRED,
  REWARDED_AD_BATTERY_BONUS_MESSAGES,
  REWARDED_AD_BATTERY_SESSION_HOURS,
  REWARDED_AD_BATTERY_SESSION_MS,
  SSV_ONLY_ADS_FLAG,
  ssvOnlyAdsEnabled,
  verifySsvRewardClaim,
} from "./ssvAdPolicy.ts";

const envOf = (map: Record<string, string>) => (name: string) => map[name];
const NOW = Date.parse("2026-12-18T12:00:00Z");

Deno.test("ssvAdPolicy: preserves official AdMob IDs and monetization invariants", () => {
  assertEquals(ADMOB_APP_ID, "ca-app-pub-4433736715872551~7866252380");
  assertEquals(ADMOB_REWARDED_UNIT_ID, "ca-app-pub-4433736715872551/5974535887");
  assertEquals(ADMOB_REWARDED_UNIT_NUMERIC, "5974535887");
  assertEquals(RECHARGE_INTERVAL_HOURS, 5);
  assertEquals(FREE_RECHARGE_MESSAGES, 5);
  assertEquals(REWARDED_AD_BATTERY_ADS_REQUIRED, 3);
  assertEquals(REWARDED_AD_BATTERY_BONUS_MESSAGES, 5);
  assertEquals(REWARDED_AD_BATTERY_SESSION_HOURS, 12);
});

Deno.test("ssvAdPolicy: ZAD_SSV_ONLY_ADS flag is OFF by default", () => {
  assertEquals(ssvOnlyAdsEnabled(envOf({})), false);
  assertEquals(ssvOnlyAdsEnabled(envOf({ [SSV_ONLY_ADS_FLAG]: "0" })), false);
  assertEquals(ssvOnlyAdsEnabled(envOf({ [SSV_ONLY_ADS_FLAG]: "1" })), true);
  assertEquals(ssvOnlyAdsEnabled(envOf({ [SSV_ONLY_ADS_FLAG]: "true" })), true);
});

Deno.test("ssvAdPolicy: 5-hour dynamic recharge refills +5 messages when cycle elapsed", () => {
  // Active window (reset in 2h): no recharge
  const mid = computeDynamicRecharge(2, NOW + 2 * 3600_000, NOW);
  assertEquals(mid.recharged, false);
  assertEquals(mid.messagesAvailable, 2);

  // Elapsed window: refills to 5 messages and schedules next reset +5h
  const due = computeDynamicRecharge(0, NOW - 1000, NOW);
  assertEquals(due.recharged, true);
  assertEquals(due.messagesAvailable, 5);
  assertEquals(due.cycleResetAtMs, NOW + RECHARGE_INTERVAL_MS);
});

Deno.test("ssvAdPolicy: 3-Ad rewarded battery grants +5 messages & 12h session on 3rd ad", () => {
  const ad1 = advanceRewardedBattery(0, NOW);
  assertEquals(ad1.adsWatched, 1);
  assertEquals(ad1.adsRemaining, 2);
  assertEquals(ad1.sessionUnlocked, false);
  assertEquals(ad1.bonusMessagesGranted, 0);

  const ad2 = advanceRewardedBattery(1, NOW);
  assertEquals(ad2.adsWatched, 2);
  assertEquals(ad2.adsRemaining, 1);
  assertEquals(ad2.sessionUnlocked, false);

  const ad3 = advanceRewardedBattery(2, NOW);
  assertEquals(ad3.adsWatched, 3);
  assertEquals(ad3.adsRemaining, 0);
  assertEquals(ad3.sessionUnlocked, true);
  assertEquals(ad3.bonusMessagesGranted, 5);
  assertEquals(ad3.sessionExpiresAtMs, NOW + REWARDED_AD_BATTERY_SESSION_MS);
});

Deno.test("ssvAdPolicy: ads shown ONLY when needed and always carry mandatory إعلان / Ad disclosure", () => {
  // Balance available -> do NOT show ad
  assertEquals(
    evaluateAdPlacement({
      remainingFreeMessages: 3,
      cycleResetAtMs: NOW + 3600_000,
      nowMs: NOW,
    }).showAd,
    false,
  );

  // Routine spend logging -> NEVER show ad
  assertEquals(
    evaluateAdPlacement({
      remainingFreeMessages: 0,
      cycleResetAtMs: NOW + 3600_000,
      context: { routineSpendLogging: true },
      nowMs: NOW,
    }).reason,
    "routine_spend_free",
  );

  // Family Care / medicines -> NEVER show ad
  assertEquals(
    evaluateAdPlacement({
      remainingFreeMessages: 0,
      cycleResetAtMs: NOW + 3600_000,
      context: { feature: "pharmacy_radar" },
      nowMs: NOW,
    }).reason,
    "family_care_exempt",
  );

  // Minor -> NEVER show ad
  assertEquals(
    evaluateAdPlacement({
      isMinor: true,
      remainingFreeMessages: 0,
      cycleResetAtMs: NOW + 3600_000,
      nowMs: NOW,
    }).reason,
    "minor_ad_blocked",
  );

  // Quota exhausted & recharge not yet due -> show ad WITH mandatory "إعلان" / "Ad" badge
  const arOffer = evaluateAdPlacement({
    remainingFreeMessages: 0,
    cycleResetAtMs: NOW + 3600_000,
    adsWatchedInCycle: 1,
    language: "ar",
    nowMs: NOW,
  });
  assertEquals(arOffer.showAd, true);
  assertEquals(arOffer.disclosure?.badge, "إعلان");
  assertEquals(arOffer.disclosure?.isAd, true);
  assertEquals(arOffer.adUnitId, ADMOB_REWARDED_UNIT_ID);
  assertEquals(arOffer.battery?.adsWatched, 1);

  const enOffer = buildAdDisclosure("en");
  assertEquals(enOffer.badge, "Ad");
  assertEquals(enOffer.isAd, true);
});

Deno.test("ssvAdPolicy: rejects client-claimed rewards without verified SSV proof when ZAD_SSV_ONLY_ADS=1", () => {
  const strictEnv = envOf({ [SSV_ONLY_ADS_FLAG]: "1" });
  const offEnv = envOf({});

  // Client claim WITHOUT SSV proof -> REJECTED when flag ON
  const rejected = verifySsvRewardClaim({
    claimSource: "client",
    userId: "user-123",
    env: strictEnv,
    nowMs: NOW,
    language: "ar",
  });
  assertEquals(rejected.granted, false);
  assertEquals(rejected.enforced, true);
  assertEquals(rejected.reason, "client_claim_rejected_ssv_required");
  assertEquals(rejected.disclosure.badge, "إعلان");

  // Client claim when flag OFF -> legacy fallback allowed
  const legacy = verifySsvRewardClaim({
    claimSource: "client",
    userId: "user-123",
    env: offEnv,
    nowMs: NOW,
  });
  assertEquals(legacy.granted, true);
  assertEquals(legacy.enforced, false);
  assertEquals(legacy.reason, "legacy_client_allowed");

  // Valid verified SSV proof -> GRANTED and advances 3-ad battery
  const validSsv = verifySsvRewardClaim({
    claimSource: "server_ssv",
    userId: "user-123",
    currentAdsWatched: 2,
    env: strictEnv,
    nowMs: NOW,
    language: "en",
    ssvProof: {
      transactionId: "admob_tx_9876543210",
      userId: "user-123",
      adUnit: ADMOB_REWARDED_UNIT_ID,
      signatureVerified: true,
      verifiedByServer: true,
      timestampMs: NOW - 5_000,
    },
  });
  assertEquals(validSsv.granted, true);
  assertEquals(validSsv.reason, "ok_ssv_verified");
  assertEquals(validSsv.disclosure.badge, "Ad");
  assertEquals(validSsv.battery?.sessionUnlocked, true);
  assertEquals(validSsv.battery?.bonusMessagesGranted, 5);
});

Deno.test("ssvAdPolicy: rejects forged, cross-user, wrong-unit, stale, and replayed SSV proofs", () => {
  const strictEnv = envOf({ [SSV_ONLY_ADS_FLAG]: "1" });
  const baseProof = {
    transactionId: "admob_tx_abcdef123",
    userId: "user-123",
    adUnit: ADMOB_REWARDED_UNIT_NUMERIC,
    signatureVerified: true,
    verifiedByServer: true,
    timestampMs: NOW - 10_000,
  };

  // Unverified signature
  assertEquals(
    verifySsvRewardClaim({
      claimSource: "server_ssv",
      userId: "user-123",
      env: strictEnv,
      nowMs: NOW,
      ssvProof: { ...baseProof, signatureVerified: false },
    }).reason,
    "unverified_ssv_signature",
  );

  // Cross-user replay attempt
  assertEquals(
    verifySsvRewardClaim({
      claimSource: "server_ssv",
      userId: "attacker-999",
      env: strictEnv,
      nowMs: NOW,
      ssvProof: baseProof,
    }).reason,
    "ssv_user_mismatch",
  );

  // Unrecognized AdMob ad unit
  assertEquals(
    verifySsvRewardClaim({
      claimSource: "server_ssv",
      userId: "user-123",
      env: strictEnv,
      nowMs: NOW,
      ssvProof: { ...baseProof, adUnit: "ca-app-pub-9999999999999999/1111111111" },
    }).reason,
    "unrecognized_ad_unit",
  );

  // Stale timestamp (> 60 minutes)
  assertEquals(
    verifySsvRewardClaim({
      claimSource: "server_ssv",
      userId: "user-123",
      env: strictEnv,
      nowMs: NOW,
      ssvProof: { ...baseProof, timestampMs: NOW - 2 * 3600_000 },
    }).reason,
    "stale_ssv_timestamp",
  );

  // Duplicate transaction replay
  assertEquals(
    verifySsvRewardClaim({
      claimSource: "server_ssv",
      userId: "user-123",
      env: strictEnv,
      nowMs: NOW,
      seenTransactionIds: new Set([baseProof.transactionId]),
      ssvProof: baseProof,
    }).reason,
    "duplicate_transaction",
  );
});
