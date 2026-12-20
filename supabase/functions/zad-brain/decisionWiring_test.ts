import { assertEquals } from "jsr:@std/assert@1";
import type { Pick } from "../_shared/awarePick.ts";
import {
  applyDecisionCard,
  buildClashImpactAlternatives,
  buildNightlyAcceptSummary,
  cityCandidate,
  cityId,
  cityContextEnabled,
  decisionCardEnabled,
  decisionInsightColumns,
  loadCityContextCandidate,
  loadNightlyAcceptSummary,
  optionImpactEnabled,
  previousCityStatusFromSends,
  rateOptionsIfEnabled,
  summarizeAcceptMetrics,
} from "./decisionWiring.ts";

const envOf = (map: Record<string, string | undefined>) => (k: string) => map[k];

const samplePick: NonNullable<Pick> = {
  key: "schedule:clash:a+b",
  kind: undefined as never,
  text: "١ تعارض، سنؤجل ١.",
  score: 0.82,
  reasons: ["مواعيد متداخلة في آخر ٤٨ ساعة"],
  alternatives: ["تأجيل مشوار التسوق", "خالد يروح بداله"],
  confidence: 0.9,
} as unknown as NonNullable<Pick>;

Deno.test("all feature flags default OFF and enable only when === '1'", () => {
  const off = envOf({});
  assertEquals(decisionCardEnabled(off), false);
  assertEquals(optionImpactEnabled(off), false);
  assertEquals(cityContextEnabled(off), false);

  for (const truthyNotOne of ["true", "on", "yes", "0", ""]) {
    const g = envOf({
      ZAD_DECISION_CARD: truthyNotOne,
      ZAD_OPTION_IMPACT: truthyNotOne,
      ZAD_CITY_CONTEXT: truthyNotOne,
    });
    assertEquals(decisionCardEnabled(g), false);
    assertEquals(optionImpactEnabled(g), false);
    assertEquals(cityContextEnabled(g), false);
  }

  const on = envOf({
    ZAD_DECISION_CARD: "1",
    ZAD_OPTION_IMPACT: "1",
    ZAD_CITY_CONTEXT: "1",
  });
  assertEquals(decisionCardEnabled(on), true);
  assertEquals(optionImpactEnabled(on), true);
  assertEquals(cityContextEnabled(on), true);
});

Deno.test("4.1 applyDecisionCard: preserves legacy text when OFF; formats Card when ZAD_DECISION_CARD=1", () => {
  const offRes = applyDecisionCard(samplePick, envOf({}));
  assertEquals(offRes.card, null);
  assertEquals(offRes.text, "١ تعارض، سنؤجل ١. تحب نرتّبها؟");
  assertEquals(decisionInsightColumns(samplePick, envOf({})), {});

  const onRes = applyDecisionCard(samplePick, envOf({ ZAD_DECISION_CARD: "1" }));
  assertEquals(onRes.card?.valid, true);
  assertEquals(onRes.card?.sure, "عالية");
  assertEquals(onRes.card?.why, "عشان مواعيد متداخلة في آخر ٤٨ ساعة");
  assertEquals(onRes.card?.others, "أو ممكن: تأجيل مشوار التسوق أو خالد يروح بداله");
  assertEquals(
    onRes.text,
    "١ تعارض، سنؤجل ١.\nعشان مواعيد متداخلة في آخر ٤٨ ساعة\nأو ممكن: تأجيل مشوار التسوق أو خالد يروح بداله\nتحب نرتّبها؟",
  );
  assertEquals(decisionInsightColumns(samplePick, envOf({ ZAD_DECISION_CARD: "1" })), {
    reasons: ["مواعيد متداخلة في آخر ٤٨ ساعة"],
    confidence: 0.9,
    alternatives: ["تأجيل مشوار التسوق", "خالد يروح بداله"],
  });
});

Deno.test("4.3 optionImpact wiring: gated behind ZAD_OPTION_IMPACT=1 and enriches clash alternatives", () => {
  const events = [
    {
      id: "a:1",
      title: "دكتور أسنان",
      person: "سلمى",
      kind: "health" as const,
      start: "2026-12-16T09:00:00Z",
      end: "2026-12-16T10:00:00Z",
      movable: true,
    },
    {
      id: "a:2",
      title: "مشوار السوبرماركت",
      person: "أحمد",
      kind: "other" as const,
      start: "2026-12-16T09:30:00Z",
      end: "2026-12-16T10:15:00Z",
      movable: true,
    },
  ];
  const plan = { move: [{ id: "a:2", reason: "دكتور أسنان أهم" }] };

  assertEquals(
    rateOptionsIfEnabled([{ id: "1", label: "x", cost: 0, minutesMoved: 30, peopleAffected: 1 }], 100, envOf({})),
    [],
  );
  assertEquals(
    buildClashImpactAlternatives({ events, plan, budgetLeft: 200, existingAlternatives: ["دكتور أسنان أهم"] }, envOf({})),
    ["دكتور أسنان أهم"],
  );

  const rated = rateOptionsIfEnabled(
    [{ id: "1", label: "x", cost: 20, minutesMoved: 30, peopleAffected: 1 }],
    100,
    envOf({ ZAD_OPTION_IMPACT: "1" }),
  );
  assertEquals(rated.length, 1);
  assertEquals(rated[0].best, true);

  const alts = buildClashImpactAlternatives(
    { events, plan, budgetLeft: 200, existingAlternatives: ["خالد فاضي وقتها"] },
    envOf({ ZAD_OPTION_IMPACT: "1" }),
  );
  assertEquals(alts, [
    "خالد فاضي وقتها",
    "تأجيل «مشوار السوبرماركت»: بلا تكلفة، تأجيل ٤٥ دقيقة (الأنسب)",
  ]);
});

Deno.test("4.19 cityContext wiring: gated behind ZAD_CITY_CONTEXT=1, privacy-safe key, reads DB only when enabled", async () => {
  const now = new Date("2026-12-18T10:00:00Z");
  const home = { city: "القاهرة", country: "EG" };
  const alex = { city: "الإسكندرية", country: "EG" };

  assertEquals(cityCandidate({ home, nowPlace: alex, previous: "home", now }, envOf({})), null);

  const cand = cityCandidate(
    { home, nowPlace: alex, previous: "home", now },
    envOf({ ZAD_CITY_CONTEXT: "1" }),
  );
  assertEquals(cand?.key, `city:domestic_trip:2026-12-18:${cityId("الإسكندرية")}`);
  assertEquals(cand?.kind, "travel");
  assertEquals(cand?.text, "أهلاً بيك في الإسكندرية. لو جاي فسحة، أقترح لك أماكن أكل وخروج؟");
  assertEquals(cand?.key.includes("الإسكندرية"), false);

  // السبب من الاسم العربي زي ما بيتخزن: عمرة، وحج في أيامه، والمدينة المنورة، وساكن مكة مش معتمر.
  const textOf = (from: { city: string; country: string }, city: string, at: string) =>
    cityCandidate({ home: from, nowPlace: { city, country: "SA" }, previous: "home", now: new Date(at) }, envOf({ ZAD_CITY_CONTEXT: "1" }))?.text;
  assertEquals(textOf(home, "مكة المكرمة", "2026-12-18T10:00:00Z"), "أهلاً بيك في مكة المكرمة. لو جاي عمرة، أمشي معاك في المناسك خطوة بخطوة؟");
  assertEquals(textOf(home, "مكة", "2026-05-26T10:00:00Z"), "أهلاً بيك في مكة. لو جاي تحج، أمشي معاك في المناسك خطوة بخطوة؟");
  assertEquals(textOf({ city: "الرياض", country: "SA" }, "المدينة المنورة", "2026-12-18T10:00:00Z"), "أهلاً بيك في المدينة المنورة. أجيب لك مواعيد الصلاة وأماكن الزيارة؟");
  assertEquals(textOf({ city: "مكة", country: "SA" }, "مكة المكرمة", "2026-12-18T10:00:00Z")?.includes("عمرة") ?? false, false);
  assertEquals(textOf({ city: "مكة", country: "SA" }, "الرياض", "2026-12-18T10:00:00Z"), "أهلاً بيك في الرياض. أظبط لك مواعيد الصلاة والمشاوير على المدينة دي؟");

  assertEquals(
    previousCityStatusFromSends([
      { channel: "aware:city:home:2026-12-10", sent_at: "2026-12-10T08:00:00Z" },
      { channel: "aware:city:domestic_trip:2026-12-15", sent_at: "2026-12-15T08:00:00Z" },
    ]),
    "domestic_trip",
  );

  let dbQueries = 0;
  const fakeSb = (profileCity: string | null, detected: { city: string; country: string } | null) => ({
    from: (table: string) => {
      dbQueries++;
      const row = table === "zad_customer_profile"
        ? (profileCity ? { city: profileCity } : null)
        : detected;
      const b: Record<string, unknown> = {};
      for (const m of ["select", "eq", "maybeSingle"]) b[m] = () => b;
      b.then = (ok: (v: unknown) => unknown) => ok({ data: row, error: null });
      return b;
    },
  });

  // Flag OFF -> zero DB reads.
  // deno-lint-ignore no-explicit-any
  const offLoad = await loadCityContextCandidate(fakeSb("القاهرة", { city: "جدة", country: "SA" }) as any, "u1", [], now, { country: "EG" }, envOf({}));
  assertEquals(offLoad, null);
  assertEquals(dbQueries, 0);

  // Flag ON -> detects abroad transition and returns candidate without PII in key.
  // deno-lint-ignore no-explicit-any
  const onLoad = await loadCityContextCandidate(fakeSb("القاهرة", { city: "جدة", country: "SA" }) as any, "u1", [], now, { country: "EG" }, envOf({ ZAD_CITY_CONTEXT: "1" }));
  assertEquals(dbQueries, 2);
  assertEquals(onLoad?.key, `city:abroad:2026-12-18:${cityId("جدة")}`);
  assertEquals(onLoad?.text, "أهلاً بيك في جدة. تحب أجهز لك شنطة الأدوية والفرق في الوقت؟");

  // Stale domestic detected city while travel_country is active must not falsely trigger "home".
  const abroadNoCity = await loadCityContextCandidate(
    // deno-lint-ignore no-explicit-any
    fakeSb("القاهرة", { city: "القاهرة", country: "EG" }) as any,
    "u1",
    [{ channel: "aware:city:abroad:2026-12-16", sent_at: "2026-12-16T08:00:00Z" }],
    now,
    { country: "EG", travel_country: "SA", travel_since: "2026-12-16T00:00:00Z" },
    envOf({ ZAD_CITY_CONTEXT: "1" }),
  );
  assertEquals(abroadNoCity, null);
});

Deno.test("4.5 nightly acceptance/correction metric summary aggregates rates, flags, and handles empty/error safely", async () => {
  const from = "2026-12-17T00:00:00Z";
  const to = "2026-12-18T00:00:00Z";

  const empty = summarizeAcceptMetrics([], from, to);
  assertEquals(empty.totals, { shown: 0, accepted: 0, corrected: 0, acceptRate: 0, correctRate: 0 });
  assertEquals(empty.hasIssues, false);
  assertEquals(empty.summaryLine, "4.5 nightly: 0 shown");

  const summary = buildNightlyAcceptSummary(
    [
      { kind: "med", shown_at: "2026-12-17T10:00:00Z", settled_at: "2026-12-17T10:05:00Z", outcome: "reward" },
      { kind: "med", shown_at: "2026-12-17T11:00:00Z", settled_at: "2026-12-17T11:05:00Z", outcome: "reward" },
      { kind: "med", shown_at: "2026-12-17T12:00:00Z", settled_at: "2026-12-17T12:05:00Z", outcome: "reward" },
      { kind: "med", shown_at: "2026-12-17T13:00:00Z", settled_at: "2026-12-17T13:05:00Z", outcome: "reward" },
      { kind: "med", shown_at: "2026-12-17T14:00:00Z", settled_at: "2026-12-17T14:05:00Z", outcome: "failure" },
      { kind: "deal", shown_at: "2026-12-17T10:00:00Z", settled_at: "2026-12-17T10:05:00Z", outcome: "failure" },
      { kind: "deal", shown_at: "2026-12-17T11:00:00Z", settled_at: "2026-12-17T11:05:00Z", outcome: "failure" },
      { kind: "deal", shown_at: "2026-12-17T12:00:00Z", settled_at: null, outcome: null },
      { kind: "deal", shown_at: "2026-12-17T13:00:00Z", settled_at: null, outcome: null },
      { kind: "deal", shown_at: "2026-12-17T14:00:00Z", settled_at: "2026-12-17T14:05:00Z", outcome: "reward" },
    ],
    [{ kind: "med", created_at: "2026-12-17T15:00:00Z" }],
    from,
    to,
  );
  assertEquals(summary.totals, { shown: 11, accepted: 5, corrected: 1, acceptRate: 0.45, correctRate: 0.09 });
  assertEquals(summary.flags.ok, ["med"]);
  assertEquals(summary.flags.noisy, ["deal"]);
  assertEquals(summary.hasIssues, true);

  const errSb = {
    from: () => {
      const b: Record<string, unknown> = {};
      for (const m of ["select", "gte", "limit"]) b[m] = () => b;
      b.then = (ok: (v: unknown) => unknown) => ok({ data: null, error: { message: "db error" } });
      return b;
    },
  };
  // deno-lint-ignore no-explicit-any
  assertEquals(await loadNightlyAcceptSummary(errSb as any, new Date(to)), null);
});

// 4.19: مدينة تانية في نفس الرحلة (مكة بعد جدة).
Deno.test("4.19 second city in one trip: one new line, silent on revisit, residents and failures stay quiet", async () => {
  const env = envOf({ ZAD_CITY_CONTEXT: "1" });
  const day1 = new Date("2026-12-18T10:00:00Z");
  const day2 = new Date("2026-12-19T10:00:00Z");
  const jeddahSend = { channel: `aware:city:domestic_trip:2026-12-18:${cityId("جدة")}`, sent_at: "2026-12-18T10:00:00Z" };
  const mk = (profileCity: string | null, detected: { city: string; country: string } | null, fail = false) => ({
    from: (table: string) => {
      const row = table === "zad_customer_profile" ? (profileCity ? { city: profileCity } : null) : detected;
      const b: Record<string, unknown> = {};
      for (const m of ["select", "eq", "maybeSingle"]) b[m] = () => b;
      b.then = (ok: (v: unknown) => unknown) => fail ? ok(Promise.reject(new Error("boom")) as unknown) : ok({ data: row, error: null });
      return b;
    },
  });
  const load = (sb: unknown, sends: { channel: string; sent_at: string }[], now: Date, e = env) =>
    // deno-lint-ignore no-explicit-any
    loadCityContextCandidate(sb as any, "u1", sends, now, { country: "SA" }, e);

  // جدة ثم مكة في يوم تاني: سطر عمرة واحد، والمفتاح فيه معرّف مكة مش الاسم.
  const mecca = await load(mk("الرياض", { city: "مكة المكرمة", country: "SA" }), [jeddahSend], day2);
  assertEquals(mecca?.text, "أهلاً بيك في مكة المكرمة. لو جاي عمرة، أمشي معاك في المناسك خطوة بخطوة؟");
  assertEquals(mecca?.key, `city:domestic_trip:2026-12-19:${cityId("مكة")}`);
  assertEquals(cityId("Mecca"), cityId("مكة المكرمة"));

  // رجوع لجدة بعد مكة: ساكت.
  const meccaSend = { channel: `aware:${mecca!.key}`, sent_at: "2026-12-19T10:00:00Z" };
  const back = await load(mk("الرياض", { city: "جدة", country: "SA" }), [jeddahSend, meccaSend], new Date("2026-12-20T10:00:00Z"));
  assertEquals(back, null);

  // ساكن مكة في مكة: مش زائر.
  assertEquals(await load(mk("مكة", { city: "مكة المكرمة", country: "SA" }), [jeddahSend], day2), null);

  // مدينتين جداد في نفس اليوم: سطر واحد بس.
  const sameDay = await load(mk("الرياض", { city: "مكة", country: "SA" }), [jeddahSend], day1);
  assertEquals(sameDay, null);

  // المدينة التانية من غير سبب معروف: ساكت (من غير سؤال تاني).
  assertEquals(await load(mk("الرياض", { city: "بريدة", country: "SA" }), [jeddahSend], day2), null);

  // الفلاج مقفول: ولا قراءة ولا سطر.
  assertEquals(await load(mk("الرياض", { city: "مكة", country: "SA" }), [jeddahSend], day2, envOf({})), null);

  // قراءة فاشلة: ساكت من غير ما يرمي.
  assertEquals(await load(mk("الرياض", { city: "مكة", country: "SA" }, true), [jeddahSend], day2), null);
});
