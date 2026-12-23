import { assert, assertEquals } from "jsr:@std/assert@1";
import {
  adGateFromEntitlementRow,
  authorizeGoogleSpend,
  checkRewardedAdGate,
  classifyFamilyCare,
  emergencyPaidGeminiKeys,
  estimateLlmCostUsd,
  estimateTtsCostUsd,
  FREE_GEMINI_KEY_TARGET,
  FREE_GROQ_KEY_TARGET,
  freeFirstKeyPlan,
  GOOGLE_BUCKET_CAPS_USD,
  householdLlmCapUsd,
  isTestAccount,
  GOOGLE_BUDGET_BUCKETS,
  GOOGLE_HARD_SAFETY_CAP_USD,
  GOOGLE_SAFETY_RESERVE_USD,
  GOOGLE_TOTAL_CREDIT_USD,
  type GoogleBudgetBucket,
  isFamilyCareExempt,
  loadUserAdGate,
  memoryBudgetStore,
  pgBudgetStore,
  planLlmRouting,
  totalBucketCapsUsd,
} from "./budgetGuard.ts";
import { type ChainStep, runVoiceChain } from "./voiceChain.ts";

Deno.test("exact Google credit caps: $10.00 credit, $9.00 hard safety cap = $2.00 + $2.50 + $3.50 + $1.00", () => {
  assertEquals(GOOGLE_TOTAL_CREDIT_USD, 10.0);
  assertEquals(GOOGLE_HARD_SAFETY_CAP_USD, 9.0);
  assertEquals(GOOGLE_SAFETY_RESERVE_USD, 1.0);
  assertEquals(GOOGLE_TOTAL_CREDIT_USD - GOOGLE_HARD_SAFETY_CAP_USD, GOOGLE_SAFETY_RESERVE_USD);

  assertEquals(GOOGLE_BUDGET_BUCKETS, [
    "google_pharmacy_paid",
    "google_maps_paid",
    "google_tts_paid",
    "google_llm_emergency",
  ]);
  assertEquals(GOOGLE_BUCKET_CAPS_USD.google_pharmacy_paid, 1.0);
  assertEquals(GOOGLE_BUCKET_CAPS_USD.google_maps_paid, 3.0);
  assertEquals(GOOGLE_BUCKET_CAPS_USD.google_tts_paid, 1.5);
  assertEquals(GOOGLE_BUCKET_CAPS_USD.google_llm_emergency, 3.5);
  assertEquals(totalBucketCapsUsd(), 9.0);
  assertEquals(totalBucketCapsUsd(), GOOGLE_HARD_SAFETY_CAP_USD);
});

Deno.test("per-bucket cap exhaustion blocks exact boundary for every bucket", async () => {
  for (const bucket of GOOGLE_BUDGET_BUCKETS) {
    const store = memoryBudgetStore();
    const cap = GOOGLE_BUCKET_CAPS_USD[bucket];
    const half = cap / 2;

    const first = await authorizeGoogleSpend(store, { bucket, costUsd: half });
    assertEquals(first.allowed, true);
    assertEquals(first.bucketSpentUsd, half);

    const second = await authorizeGoogleSpend(store, { bucket, costUsd: half });
    assertEquals(second.allowed, true);
    assertEquals(second.bucketSpentUsd, cap);

    // One micro-cent over the bucket cap MUST fail closed.
    const over = await authorizeGoogleSpend(store, { bucket, costUsd: 0.000001 });
    assertEquals(over.allowed, false);
    assertEquals(over.reason, "bucket_cap_exhausted");
    assertEquals(over.bucketSpentUsd, cap);
    assertEquals(store.snapshot().buckets[bucket].spentUsd, cap);
  }
});

Deno.test("global $9.00 hard cap blocks spend even when an individual bucket has room", async () => {
  // Spend $8.90 across 3 buckets, leaving $0.10 globally while google_llm_emergency still has bucket room.
  const store = memoryBudgetStore({
    google_pharmacy_paid: 1.0,
    google_maps_paid: 3.0,
    google_tts_paid: 1.5,
    google_llm_emergency: 3.4,
  });
  assertEquals(store.snapshot().totalSpentUsd, 8.9);

  // $0.10 fits exactly to $9.00
  const ok = await authorizeGoogleSpend(store, { bucket: "google_llm_emergency", costUsd: 0.1 });
  assertEquals(ok.allowed, true);
  assertEquals(ok.totalSpentUsd, 9.0);

  // Now global cap is $9.00; even a lowered global cap scenario enforces global_cap_exhausted before bucket cap.
  const storeTight = memoryBudgetStore(
    { google_pharmacy_paid: 1.0, google_maps_paid: 3.0, google_tts_paid: 1.5, google_llm_emergency: 2.5 },
    {},
    8.5, // tight global cap < sum of bucket caps
  );
  const within = await authorizeGoogleSpend(storeTight, { bucket: "google_llm_emergency", costUsd: 0.5 });
  assertEquals(within.allowed, true);
  assertEquals(within.totalSpentUsd, 8.5);

  const blocked = await authorizeGoogleSpend(storeTight, { bucket: "google_llm_emergency", costUsd: 0.01 });
  assertEquals(blocked.allowed, false);
  assertEquals(blocked.reason, "global_cap_exhausted");
  assertEquals(storeTight.snapshot().buckets.google_llm_emergency.spentUsd, 3.0);
});

Deno.test("free-first LLM routing ALWAYS orders 10 Gemini free keys + 10 Groq keys before google_llm_emergency", () => {
  assertEquals(FREE_GEMINI_KEY_TARGET, 10);
  assertEquals(FREE_GROQ_KEY_TARGET, 10);

  const free10 = Array.from({ length: 10 }, (_, i) => `gfree_${i + 1}`);
  const groq10 = Array.from({ length: 10 }, (_, i) => `groq_${i + 1}`);
  const paid1 = ["gpaid_emg_1"];

  assertEquals(
    planLlmRouting({ freeGeminiKeys: free10, groqKeys: groq10, emergencyPaidKeys: paid1 }),
    ["gemini_free", "groq_free", "google_llm_emergency"],
  );

  const steps = freeFirstKeyPlan({ freeGeminiKeys: free10, groqKeys: groq10, emergencyPaidKeys: paid1 });
  assertEquals(steps.length, 21);
  assertEquals(steps.slice(0, 10).map((s) => s.stage), Array(10).fill("gemini_free"));
  assertEquals(steps.slice(0, 10).map((s) => s.key), free10);
  assertEquals(steps.slice(10, 20).map((s) => s.stage), Array(10).fill("groq_free"));
  assertEquals(steps.slice(10, 20).map((s) => s.key), groq10);
  assertEquals(steps[20], { stage: "google_llm_emergency", keyIndex: 0, key: "gpaid_emg_1" });

  // Strict paid-only (e.g. glucose privacy lane) never touches free pools.
  assertEquals(
    planLlmRouting({ freeGeminiKeys: free10, groqKeys: groq10, emergencyPaidKeys: paid1, strictPaidOnly: true }),
    ["google_llm_emergency"],
  );
});

Deno.test("Rewarded Ad gate enforces free-tier gate and honors paid subscribers + ad unlock", async () => {
  // Free user without ad and not family care -> blocked BEFORE touching budget store.
  const store = memoryBudgetStore();
  const denied = await authorizeGoogleSpend(store, {
    bucket: "google_maps_paid",
    costUsd: 0.032,
    adGate: { tier: "free", hasRewardedAdCredit: false, familyCare: { feature: "nearby_pois", text: "supermarket" } },
  });
  assertEquals(denied.allowed, false);
  assertEquals(denied.reason, "rewarded_ad_required");
  assertEquals(denied.adGateReason, "rewarded_ad_required");
  assertEquals(store.snapshot().totalSpentUsd, 0, "ad-denied call must spend $0");

  // Free user WITH rewarded ad unlocked -> allowed and deducts budget.
  const unlocked = await authorizeGoogleSpend(store, {
    bucket: "google_maps_paid",
    costUsd: 0.032,
    adGate: { tier: "free", hasRewardedAdCredit: true, familyCare: { feature: "nearby_pois", text: "supermarket" } },
  });
  assertEquals(unlocked.allowed, true);
  assertEquals(unlocked.adGateReason, "rewarded_ad_unlocked");
  assertEquals(store.snapshot().buckets.google_maps_paid.spentUsd, 0.032);

  // Paid subscriber -> allowed without ad.
  const sub = checkRewardedAdGate({ tier: "pro", hasRewardedAdCredit: false });
  assertEquals(sub, { allowed: true, reason: "paid_subscriber" });

  // Expired paid tier treated as free (fail-closed).
  const expired = adGateFromEntitlementRow({
    tier: "pro",
    tier_expires_at: "2020-01-01T00:00:00Z",
    ad_attempts_left: 0,
  }, null, "google_llm_emergency", Date.parse("2026-12-18T00:00:00Z"));
  assertEquals(checkRewardedAdGate(expired), { allowed: false, reason: "rewarded_ad_required" });

  // Active rewarded ad voice credit unlocks google_tts_paid.
  const voiceAd = adGateFromEntitlementRow({
    tier: "free",
    ad_voice_left: 2,
    ad_attempts_left: 0,
  }, null, "google_tts_paid", Date.parse("2026-12-18T00:00:00Z"));
  assertEquals(checkRewardedAdGate(voiceAd), { allowed: true, reason: "rewarded_ad_unlocked" });
});

Deno.test("Family Care exemption: medicines, doses, health/care plans, pharmacy radar, emergencies NEVER blocked by Rewarded Ad gate", async () => {
  const exemptCases = [
    { feature: "pharmacy_radar", expected: "pharmacy_radar" },
    { feature: "dose_missed", expected: "doses" },
    { feature: "care_plan", expected: "health_care_plan" },
    { feature: "emergency", expected: "emergency" },
    { tools: ["log_pharmacy_dose"], expected: "doses" },
    { tools: ["emergency_card"], expected: "emergency" },
    { tools: ["record_care_check"], expected: "health_care_plan" },
    { text: "أقرب صيدلية فيها دواء الضغط", expected: "medicines" },
    { text: "بابا نسي جرعة الدوا النهارده", expected: "doses" },
    { text: "قست السكر وطلع ٣٠٠", expected: "health_care_plan" },
    { text: "الحقني فيه نزيف وعايز إسعاف طوارئ", expected: "emergency" },
    { text: "My daughter has a high fever, need medicine dose", expected: "doses" },
    { text: "Acil ambulans lazım hastane", expected: "emergency" },
  ];

  for (const c of exemptCases) {
    const cls = classifyFamilyCare(c);
    assertEquals(cls.exempt, true, JSON.stringify(c));
    assertEquals(cls.reason, c.expected, JSON.stringify(c));
    assertEquals(isFamilyCareExempt(c), true);

    const ad = checkRewardedAdGate({ tier: "free", hasRewardedAdCredit: false, familyCare: c });
    assertEquals(ad.allowed, true, JSON.stringify(c));
    assertEquals(ad.reason, "family_care_exempt");
  }

  // Non-care shopping/restaurant request is NOT exempt.
  assertEquals(isFamilyCareExempt({ feature: "nearby_pois", text: "عايز مطعم بيتزا وسوبرماركت" }), false);

  // Even Family Care exempt requests are STILL hard-capped by the $9.00 / per-bucket safety cap!
  const full = memoryBudgetStore({ google_pharmacy_paid: 1.0 });
  const capped = await authorizeGoogleSpend(full, {
    bucket: "google_pharmacy_paid",
    adGate: { tier: "free", hasRewardedAdCredit: false, familyCare: { feature: "pharmacy_radar" } },
  });
  assertEquals(capped.allowed, false);
  assertEquals(capped.reason, "bucket_cap_exhausted");
  assertEquals(capped.adGateReason, "family_care_exempt");
});

Deno.test("fail-closed on null store, RPC error, thrown exception, malformed payload, invalid cost/bucket", async () => {
  // Null store
  const noStore = await authorizeGoogleSpend(null, { bucket: "google_tts_paid", costUsd: 0.005 });
  assertEquals(noStore.allowed, false);
  assertEquals(noStore.reason, "budget_store_unavailable");

  // RPC error
  const rpcErrStore = pgBudgetStore({
    rpc: () => Promise.resolve({ data: null, error: { message: "connection refused" } }),
  });
  const errRes = await authorizeGoogleSpend(rpcErrStore, { bucket: "google_maps_paid" });
  assertEquals(errRes.allowed, false);
  assertEquals(errRes.reason, "budget_store_unavailable");

  // RPC throws
  const throwStore = pgBudgetStore({
    rpc: () => Promise.reject(new Error("db timeout")),
  });
  const throwRes = await authorizeGoogleSpend(throwStore, { bucket: "google_llm_emergency" });
  assertEquals(throwRes.allowed, false);
  assertEquals(throwRes.reason, "budget_store_unavailable");

  // Malformed RPC payload
  const badPayloadStore = pgBudgetStore({
    rpc: () => Promise.resolve({ data: "unexpected", error: null }),
  });
  const badRes = await authorizeGoogleSpend(badPayloadStore, { bucket: "google_pharmacy_paid" });
  assertEquals(badRes.allowed, false);
  assertEquals(badRes.reason, "budget_store_unavailable");

  // Invalid cost / unknown bucket
  const mem = memoryBudgetStore();
  assertEquals((await authorizeGoogleSpend(mem, { bucket: "google_tts_paid", costUsd: 0 })).reason, "invalid_request");
  assertEquals((await authorizeGoogleSpend(mem, { bucket: "google_tts_paid", costUsd: -1 })).reason, "invalid_request");
  assertEquals((await authorizeGoogleSpend(mem, { bucket: "google_tts_paid", costUsd: NaN })).reason, "invalid_request");
  assertEquals(
    (await authorizeGoogleSpend(mem, { bucket: "made_up_bucket" as GoogleBudgetBucket })).reason,
    "unknown_bucket",
  );

  // loadUserAdGate fails closed on DB error and short-circuits on Family Care without touching DB.
  let queried = false;
  const fakeSb = {
    from: () => {
      queried = true;
      throw new Error("db down");
    },
    rpc: () => Promise.resolve({ data: null, error: null }),
  };
  const careGate = await loadUserAdGate(fakeSb, "u1", { feature: "dose_reminder" }, "google_tts_paid");
  assertEquals(queried, false, "Family Care short-circuits without DB lookup");
  assertEquals(checkRewardedAdGate(careGate).allowed, true);

  const nonCareGate = await loadUserAdGate(fakeSb, "u1", { feature: "nearby_pois", text: "mall" }, "google_maps_paid");
  assertEquals(queried, true);
  assertEquals(checkRewardedAdGate(nonCareGate), { allowed: false, reason: "rewarded_ad_required" });
});

Deno.test("voiceChain integration: google_tts_paid respects its monthly cap, Rewarded Ad gate, Family Care exemption, and falls back gracefully", async () => {
  const ran: string[] = [];
  const makeSteps = (): ChainStep<string>[] => [
    { id: "gemini_paid", run: () => { ran.push("gemini_paid"); return Promise.resolve({ ok: true, value: "paid-pcm" }); } },
    { id: "azure", run: () => { ran.push("azure"); return Promise.resolve({ ok: true, value: "azure-pcm" }); } },
  ];

  // 1) Free user without ad on regular chat -> gemini_paid skipped, falls back gracefully to azure
  const store = memoryBudgetStore();
  ran.length = 0;
  const deniedReasons: string[] = [];
  const hit1 = await runVoiceChain(makeSteps(), null, () => 0, {
    store,
    adGate: { tier: "free", hasRewardedAdCredit: false, familyCare: { text: "مصاريف الشهر" } },
    costUsd: 0.5,
    onDenied: (_id, r) => deniedReasons.push(r.reason),
  });
  assertEquals(hit1, { id: "azure", value: "azure-pcm" });
  assertEquals(ran, ["azure"]);
  assertEquals(deniedReasons, ["rewarded_ad_required"]);
  assertEquals(store.snapshot().buckets.google_tts_paid.spentUsd, 0);

  // 2) Free user without ad on dose_missed (Family Care exempt) -> gemini_paid allowed!
  ran.length = 0;
  const hit2 = await runVoiceChain(makeSteps(), null, () => 0, {
    store,
    adGate: { tier: "free", hasRewardedAdCredit: false, familyCare: { feature: "dose_missed", text: "خد دواك" } },
    costUsd: 1.5,
  });
  assertEquals(hit2, { id: "gemini_paid", value: "paid-pcm" });
  assertEquals(ran, ["gemini_paid"]);
  assertEquals(store.snapshot().buckets.google_tts_paid.spentUsd, 1.5);

  // 3) Budget now exhausted -> fails closed even for paid subscriber, falls back to azure (or null -> text)
  ran.length = 0;
  deniedReasons.length = 0;
  const hit3 = await runVoiceChain(makeSteps(), null, () => 0, {
    store,
    adGate: { tier: "pro", isPaidSubscriber: true },
    costUsd: 0.005,
    onDenied: (_id, r) => deniedReasons.push(r.reason),
  });
  assertEquals(hit3, { id: "azure", value: "azure-pcm" });
  assertEquals(ran, ["azure"]);
  assertEquals(deniedReasons, ["bucket_cap_exhausted"]);

  // 4) If only gemini_paid is in the chain and budget is exhausted -> returns null (graceful text fallback, no crash)
  ran.length = 0;
  const hit4 = await runVoiceChain([makeSteps()[0]], null, () => 0, {
    store,
    adGate: { tier: "pro", isPaidSubscriber: true },
    costUsd: 0.005,
  });
  assertEquals(hit4, null);
  assertEquals(ran, []);
});

Deno.test("helpers: emergencyPaidGeminiKeys and positive bounded cost estimators", () => {
  const env = (k: string) => ({
    ZAD_EMERGENCY_PAID_KEY_1: "ep1",
    ZAD_EMERGENCY_PAID_KEY_2: "ep2",
    ZAD_EMERGENCY_PAID_KEY: "ep1",
    ZAD_GOOGLE_EMERGENCY_KEY: "ep3",
  })[k];
  assertEquals(emergencyPaidGeminiKeys(env), ["ep1", "ep2", "ep3"]);
  assert(estimateTtsCostUsd(200) > 0 && estimateTtsCostUsd(200) <= GOOGLE_BUCKET_CAPS_USD.google_tts_paid);
  assert(estimateLlmCostUsd(3000, 1000) > 0 && estimateLlmCostUsd(3000, 1000) <= GOOGLE_BUCKET_CAPS_USD.google_llm_emergency);
});

Deno.test("pgBudgetStore names the spender and the household cap; only test accounts answer true", async () => {
  const seen: Array<Record<string, unknown>> = [];
  const sb = {
    rpc: (_fn: string, args: Record<string, unknown>) => {
      seen.push(args);
      return Promise.resolve({ data: { allowed: false, reason: "household_cap_exhausted" }, error: null });
    },
  };
  const r = await authorizeGoogleSpend(pgBudgetStore(sb, "u1"), { bucket: "google_llm_emergency" });
  assertEquals(r.reason, "household_cap_exhausted");
  assertEquals(seen[0].p_user, "u1");
  assert("p_household_cap_usd" in seen[0]);
  await authorizeGoogleSpend(pgBudgetStore(sb), { bucket: "google_llm_emergency" });
  assert(!("p_user" in seen[1]));

  assertEquals(householdLlmCapUsd(() => "1.25"), 1.25);
  assertEquals(householdLlmCapUsd(() => "0"), 0);
  for (const bad of [undefined, "", "abc", "-1"]) assertEquals(householdLlmCapUsd(() => bad), null);

  assertEquals(await isTestAccount({ rpc: () => Promise.resolve({ data: true, error: null }) }, "u"), true);
  assertEquals(await isTestAccount({ rpc: () => Promise.resolve({ data: true, error: { message: "x" } }) }, "u"), false);
  assertEquals(await isTestAccount({ rpc: () => Promise.reject(new Error("down")) }, "u"), false);
});
