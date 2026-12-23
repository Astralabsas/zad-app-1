// End-to-end zad-brain budgetGuard + callModel routing tests.
// Sets 10 Gemini free keys + 10 Groq keys + 1 emergency paid key before importing callModel.ts
// so module-level key pools reflect the exact free-first production topology.
import { assert, assertEquals, assertRejects } from "jsr:@std/assert@1";
import {
  familyCareFromHistory,
  GOOGLE_BUCKET_CAPS_USD,
  GOOGLE_HARD_SAFETY_CAP_USD,
  GOOGLE_TOTAL_CREDIT_USD,
  guardEmergencyLlmCall,
  memoryBudgetStore,
  totalBucketCapsUsd,
  withBudgetGuard,
} from "./budgetGuard.ts";

const ENV_KEYS: string[] = [];
function setEnv(k: string, v: string) {
  Deno.env.set(k, v);
  ENV_KEYS.push(k);
}

setEnv("ZAD_PROVIDER", "gemini");
setEnv("ZAD_BACKGROUND_KEYS", "0");
setEnv("ZAD_PAID_KEYS", "0");
setEnv("ZAD_MODEL_FALLBACKS", "free-model-1");
for (let i = 1; i <= 10; i++) {
  setEnv(`ZAD_API_KEY_${i}`, `gfree_key_${i}`);
  setEnv(`GROQ_API_KEY_${i}`, `groq_key_${i}`);
}
setEnv("ZAD_EMERGENCY_PAID_KEY_1", "gpaid_emergency_secret_1");

const { callModel, setModelCooldownMsForTests } = await import("./callModel.ts?budget-guard-e2e");

// Clean up numbered env vars so later test files in the same process stay isolated.
for (const k of ENV_KEYS) {
  if (k !== "ZAD_PROVIDER") Deno.env.delete(k);
}
setModelCooldownMsForTests(0);

const quota429 = (retrySec = 600) =>
  new Response(
    JSON.stringify({
      error: {
        code: 429,
        details: [{
          "@type": "type.googleapis.com/google.rpc.QuotaFailure",
          violations: [{ quotaId: "GenerateRequestsPerDayPerProjectPerModel-FreeTier", quotaValue: "20" }],
        }],
      },
    }),
    { status: 429, headers: { "retry-after": String(retrySec) } },
  );

const geminiOk = (text: string) =>
  new Response(
    JSON.stringify({
      candidates: [{ content: { parts: [{ text }] } }],
      usageMetadata: { promptTokenCount: 12, candidatesTokenCount: 4 },
    }),
    { status: 200 },
  );

function stubPoolFetch(opts: { emergencyOkText?: string } = {}) {
  const events: Array<{ provider: "gemini_free" | "groq" | "gemini_emergency"; key: string }> = [];
  const original = globalThis.fetch;
  globalThis.fetch = ((input: string | URL | Request, init?: RequestInit) => {
    const url = String(input instanceof Request ? input.url : input);
    if (url.includes("api.groq.com")) {
      const key = String((init?.headers as Record<string, string>)?.authorization ?? "").replace("Bearer ", "");
      events.push({ provider: "groq", key });
      return Promise.resolve(quota429(600));
    }
    const key = new URL(url).searchParams.get("key") ?? "";
    if (key.startsWith("gpaid_emergency_")) {
      events.push({ provider: "gemini_emergency", key });
      return Promise.resolve(geminiOk(opts.emergencyOkText ?? "من الاحتياطي المدفوع"));
    }
    events.push({ provider: "gemini_free", key });
    return Promise.resolve(quota429(600));
  }) as typeof fetch;
  return { events, restore: () => { globalThis.fetch = original; } };
}

const BASE = {
  model: "free-model-1",
  system: "system prompt",
  tools: [],
};

Deno.test("zad-brain budgetGuard re-exports exact $9.00/$10.00 caps and detects Family Care from turn history/tools", () => {
  assertEquals(GOOGLE_TOTAL_CREDIT_USD, 10.0);
  assertEquals(GOOGLE_HARD_SAFETY_CAP_USD, 9.0);
  assertEquals(GOOGLE_BUCKET_CAPS_USD, {
    google_pharmacy_paid: 1.0,
    google_maps_paid: 3.0,
    google_tts_paid: 1.5,
    google_llm_emergency: 3.5,
  });
  assertEquals(totalBucketCapsUsd(), 9.0);

  const fromTool = familyCareFromHistory([
    { role: "user", text: "تمام" },
    { role: "assistant", toolCalls: [{ name: "log_pharmacy_dose" }] },
  ]);
  assertEquals(fromTool.tools, ["log_pharmacy_dose"]);
});

Deno.test("free-first order: ALL 10 Gemini free keys THEN ALL 10 Groq keys are tried BEFORE google_llm_emergency", async () => {
  const store = memoryBudgetStore();
  const s = stubPoolFetch({ emergencyOkText: "رد الطوارئ" });
  const decisions: string[] = [];
  try {
    const reply = await withBudgetGuard(
      {
        store,
        adGate: { tier: "free", hasRewardedAdCredit: true },
        onDecision: (d) => decisions.push(`${d.allowed}:${d.reason}:${d.adGateReason}`),
      },
      () => callModel({ ...BASE, history: [{ role: "user", text: "حلل مصاريفي الشهر ده" }] }),
    );
    assertEquals(reply.text, "رد الطوارئ");
    assertEquals(decisions, ["true:ok:rewarded_ad_unlocked"]);

    // Verify exact stage order: 10 distinct Gemini free keys FIRST, then 10 distinct Groq keys SECOND, then emergency paid LAST.
    const freeEvents = s.events.filter((e) => e.provider === "gemini_free");
    const groqEvents = s.events.filter((e) => e.provider === "groq");
    const emgEvents = s.events.filter((e) => e.provider === "gemini_emergency");

    assertEquals(new Set(freeEvents.map((e) => e.key)).size, 10, "all 10 free Gemini keys must be tried");
    assertEquals(new Set(groqEvents.map((e) => e.key)).size, 10, "all 10 Groq keys must be tried");
    assertEquals(emgEvents.length, 1, "emergency paid key called once after both free pools exhausted");

    const lastFreeIdx = s.events.findLastIndex((e) => e.provider === "gemini_free");
    const firstGroqIdx = s.events.findIndex((e) => e.provider === "groq");
    const lastGroqIdx = s.events.findLastIndex((e) => e.provider === "groq");
    const firstEmgIdx = s.events.findIndex((e) => e.provider === "gemini_emergency");

    assert(lastFreeIdx < firstGroqIdx, "all free Gemini keys must run before Groq");
    assert(lastGroqIdx < firstEmgIdx, "all Groq keys must run before google_llm_emergency");
    assert(store.snapshot().buckets.google_llm_emergency.spentUsd > 0);
  } finally {
    s.restore();
  }
});

Deno.test("Rewarded Ad gate blocks free user without ad on non-family-care turn; emergency paid key is NEVER called", async () => {
  const store = memoryBudgetStore();
  const s = stubPoolFetch();
  try {
    const err = await assertRejects(() =>
      withBudgetGuard(
        { store, adGate: { tier: "free", hasRewardedAdCredit: false } },
        () => callModel({ ...BASE, history: [{ role: "user", text: "احسب مصاريف القهوة" }] }),
      )
    );
    assert(String(err).includes("rewarded_ad_required"), String(err));
    assert(!String(err).includes("gpaid_emergency_secret_1"), "must never leak secret key in error");
    assertEquals(s.events.filter((e) => e.provider === "gemini_emergency").length, 0);
    assertEquals(store.snapshot().totalSpentUsd, 0);
  } finally {
    s.restore();
  }
});

Deno.test("Family Care exemption bypasses Rewarded Ad gate for medicines/doses/health/emergency turns", async () => {
  const store = memoryBudgetStore();
  const s = stubPoolFetch({ emergencyOkText: "رد رعاية العيلة" });
  const reasons: Array<string | undefined> = [];
  try {
    const reply = await withBudgetGuard(
      {
        store,
        adGate: { tier: "free", hasRewardedAdCredit: false },
        onDecision: (d) => reasons.push(`${d.adGateReason}:${d.familyCareReason}`),
      },
      () => callModel({ ...BASE, history: [{ role: "user", text: "ميعاد جرعة دواء الضغط لبابا" }] }),
    );
    assertEquals(reply.text, "رد رعاية العيلة");
    assertEquals(reasons, ["family_care_exempt:doses"]);
    assertEquals(s.events.filter((e) => e.provider === "gemini_emergency").length, 1);
    assert(store.snapshot().buckets.google_llm_emergency.spentUsd > 0);
  } finally {
    s.restore();
  }
});

Deno.test("fail-closed on google_llm_emergency bucket exhaustion, $9.00 global exhaustion, and missing store", async () => {
  const s = stubPoolFetch();
  try {
    // 1) Bucket cap exhausted -> fails closed even for Family Care / paid subscriber
    const exhaustedBucket = memoryBudgetStore({ google_llm_emergency: 3.5 });
    const err1 = await assertRejects(() =>
      withBudgetGuard(
        { store: exhaustedBucket, adGate: { tier: "pro", isPaidSubscriber: true } },
        () => callModel({ ...BASE, history: [{ role: "user", text: "الحقني طوارئ" }] }),
      )
    );
    assert(String(err1).includes("bucket_cap_exhausted"), String(err1));
    assertEquals(s.events.filter((e) => e.provider === "gemini_emergency").length, 0);

    // 2) Global cap ($9.00) exhausted -> fails closed
    const exhaustedGlobal = memoryBudgetStore({
      google_pharmacy_paid: 1.0,
      google_maps_paid: 3.0,
      google_tts_paid: 1.5,
      google_llm_emergency: 3.5,
    });
    const dGlobal = await guardEmergencyLlmCall({
      history: [{ role: "user", text: "طوارئ" }],
      costUsd: 0.002,
      ctx: { store: exhaustedGlobal, adGate: { tier: "pro", isPaidSubscriber: true } },
    });
    assertEquals(dGlobal.allowed, false);

    // 3) No budget context / null store -> strictly fails closed (emergency paid key NEVER called)
    const err3 = await assertRejects(() =>
      callModel({ ...BASE, history: [{ role: "user", text: "ميعاد الدوا" }] })
    );
    assert(String(err3).includes("budget_store_unavailable"), String(err3));
    assertEquals(s.events.filter((e) => e.provider === "gemini_emergency").length, 0);
  } finally {
    s.restore();
  }
});

Deno.test("PAID_TIER: free_busy, internal free-key lane, and cooling models spend $0; primary+emergency never double-charge", async () => {
  const paidEnv: Record<string, string> = {
    ZAD_PROVIDER: "gemini",
    ZAD_PAID_KEY_1: "paid_primary_1",
    ZAD_API_KEY_1: "free_internal_1",
    GROQ_API_KEY_1: "groq_fallback_1",
    ZAD_EMERGENCY_PAID_KEY_1: "paid_emg_2",
    ZAD_MODEL_FALLBACKS: "paid-model-1",
  };
  for (const [k, v] of Object.entries(paidEnv)) Deno.env.set(k, v);
  const paidMod = await import("./callModel.ts?budget-guard-paid-tier");
  for (const k of Object.keys(paidEnv)) if (k !== "ZAD_PROVIDER") Deno.env.delete(k);
  paidMod.setModelCooldownMsForTests(0);

  const original = globalThis.fetch;
  try {
    // 1) free_busy goes straight to Groq -> $0 spent from google_llm_emergency even with PAID_TIER
    const store1 = memoryBudgetStore();
    globalThis.fetch = ((input: string | URL | Request) => {
      if (String(input).includes("api.groq.com")) {
        return Promise.resolve(
          new Response(JSON.stringify({ choices: [{ message: { content: "من جروك" } }], usage: {} }), { status: 200 }),
        );
      }
      throw new Error("free_busy must not call Gemini");
    }) as typeof fetch;
    const r1 = await paidMod.inLane("free_busy", () =>
      withBudgetGuard(
        { store: store1, adGate: { tier: "free", hasRewardedAdCredit: false } },
        () => paidMod.callModel({ model: "paid-model-1", system: "s", tools: [], history: [{ role: "user", text: "أهلاً" }] }),
      )
    );
    assertEquals(r1.text, "من جروك");
    const backupCtx = { store: memoryBudgetStore(), backupModel: false };
    await paidMod.inLane("free_busy", () =>
      withBudgetGuard(backupCtx, () =>
        paidMod.callModel({ model: "paid-model-1", system: "s", tools: [], history: [{ role: "user", text: "أهلاً" }] })));
    assertEquals(backupCtx.backupModel, true, "a Groq answer marks the turn");

    // A streamed call on the paid key obeys the same caps: refused before any request leaves.
    globalThis.fetch = (() => {
      throw new Error("a refused stream must not reach Gemini");
    }) as typeof fetch;
    const spentOut = memoryBudgetStore({ google_llm_emergency: 3.5 });
    const refused = await assertRejects(() =>
      withBudgetGuard({ store: spentOut }, () =>
        paidMod.streamGeminiTurn({
          model: "paid-model-1", system: "s", tools: [], history: [{ role: "user", text: "أهلاً" }], onText: () => {},
        }))
    );
    assert(String(refused).includes("bucket_cap_exhausted"), String(refused));
    assertEquals(store1.snapshot().buckets.google_llm_emergency.calls, 0);
    assertEquals(store1.snapshot().totalSpentUsd, 0);

    // 2) internal lane uses free INTERNAL_KEYS -> $0 spent and never blocked by Rewarded Ad gate
    const store2 = memoryBudgetStore();
    const internalKeysSeen: string[] = [];
    globalThis.fetch = ((input: string | URL | Request) => {
      internalKeysSeen.push(new URL(String(input)).searchParams.get("key") ?? "");
      return Promise.resolve(geminiOk("من المفتاح المجاني الداخلي"));
    }) as typeof fetch;
    const r2 = await paidMod.inLane("internal", () =>
      withBudgetGuard(
        { store: store2, adGate: { tier: "free", hasRewardedAdCredit: false } },
        () => paidMod.callModel({ model: "paid-model-1", system: "s", tools: [], history: [{ role: "user", text: "اختبار" }] }),
      )
    );
    assertEquals(r2.text, "من المفتاح المجاني الداخلي");
    const primary = { store: memoryBudgetStore({ google_llm_emergency: 0 }), backupModel: false };
    await paidMod.inLane("internal", () =>
      withBudgetGuard(primary, () =>
        paidMod.callModel({ model: "paid-model-1", system: "s", tools: [], history: [{ role: "user", text: "اختبار" }] })));
    assertEquals(primary.backupModel, false, "the intended model is not marked");
    internalKeysSeen.pop();
    assertEquals(internalKeysSeen, ["free_internal_1"]);
    assertEquals(store2.snapshot().buckets.google_llm_emergency.calls, 0);

    // 3) All Gemini models cooling down -> straight to Groq -> $0 spent from google_llm_emergency
    paidMod.setModelCooldownMsForTests(60_000);
    const store3 = memoryBudgetStore();
    let mode: "cool" | "after" = "cool";
    globalThis.fetch = ((input: string | URL | Request) => {
      if (String(input).includes("api.groq.com")) {
        return Promise.resolve(
          new Response(JSON.stringify({ choices: [{ message: { content: "جروك بعد التهدئة" } }], usage: {} }), { status: 200 }),
        );
      }
      if (mode === "after") throw new Error("cooling model must not be called");
      return Promise.resolve(new Response(JSON.stringify({ error: { code: 503 } }), { status: 503 }));
    }) as typeof fetch;
    // First call triggers cooldown without budget guard; second call runs with budget guard while cooling.
    await paidMod.callModel({ model: "paid-model-1", system: "s", tools: [], history: [{ role: "user", text: "أول مرة" }] });
    mode = "after";
    const r3 = await withBudgetGuard(
      { store: store3, adGate: { tier: "pro", isPaidSubscriber: true } },
      () => paidMod.callModel({ model: "paid-model-1", system: "s", tools: [], history: [{ role: "user", text: "تاني مرة" }] }),
    );
    assertEquals(r3.text, "جروك بعد التهدئة");
    assertEquals(store3.snapshot().buckets.google_llm_emergency.calls, 0);
    paidMod.setModelCooldownMsForTests(0);

    // 4) Both PAID_TIER primary and EMERGENCY_PAID_KEYS present: primary fails + Groq fails ->
    //    falls through to EMERGENCY_PAID_KEYS with EXACTLY ONE budget charge (no double-charge).
    const store4 = memoryBudgetStore();
    globalThis.fetch = ((input: string | URL | Request) => {
      const url = String(input);
      if (url.includes("api.groq.com")) return Promise.resolve(quota429(600));
      const key = new URL(url).searchParams.get("key") ?? "";
      if (key === "paid_emg_2") return Promise.resolve(geminiOk("من الطوارئ بدون خصم مزدوج"));
      return Promise.resolve(quota429(600));
    }) as typeof fetch;
    const r4 = await withBudgetGuard(
      { store: store4, adGate: { tier: "pro", isPaidSubscriber: true } },
      () => paidMod.callModel({ model: "paid-model-1", system: "s", tools: [], history: [{ role: "user", text: "سؤال" }] }),
    );
    assertEquals(r4.text, "من الطوارئ بدون خصم مزدوج");
    assertEquals(store4.snapshot().buckets.google_llm_emergency.calls, 1, "must charge google_llm_emergency at most once per callModel");
  } finally {
    globalThis.fetch = original;
    paidMod.setModelCooldownMsForTests(0);
  }
});
