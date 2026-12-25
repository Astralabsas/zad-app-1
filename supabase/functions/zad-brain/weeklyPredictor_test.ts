import { assert, assertEquals } from "jsr:@std/assert@1";
import {
  pickFreshWeeklyIdea,
  planWeeklyDigest,
  predictBrokenRoutines,
  predictRisingBillDeltas,
  predictUpcomingStockouts,
  runWeeklyPredictor,
  weeklyCandidates,
  weeklyPredictEnabled,
} from "./weeklyPredictor.ts";
import { isoWeekKey } from "./weekKey.ts";

// 2026-12-18 10:00 UTC -> 12:00 Africa/Cairo (خارج ساعات الهدوء 23..7)
const DAY_NOW = new Date("2026-12-18T10:00:00Z");
// 2026-12-18 23:00 UTC -> 01:00 Africa/Cairo (جوه ساعات الهدوء 23..7)
const QUIET_NOW = new Date("2026-12-18T23:00:00Z");
const daysAgo = (d: number) => new Date(DAY_NOW.getTime() - d * 86_400_000).toISOString();

Deno.test("4.28: ZAD_WEEKLY_PREDICT flag defaults OFF and enables only on === '1'", () => {
  assertEquals(weeklyPredictEnabled(() => undefined), false);
  assertEquals(weeklyPredictEnabled(() => "0"), false);
  assertEquals(weeklyPredictEnabled(() => "1"), true);
});

Deno.test("4.28: numeric weekly predictions for stockouts, rising bill delta, and broken routine", () => {
  const stock = predictUpcomingStockouts(
    [
      {
        id: "inv1",
        name: "حليب",
        quantity: 3,
        readings: [
          { qty: 10, at: daysAgo(7) },
          { qty: 7, at: daysAgo(4) },
          { qty: 4, at: daysAgo(1) },
        ],
        confidence: 0.85,
      },
      { id: "inv2", name: "رنجة", quantity: 1, dailyRate: 1, restockMode: "occasional" },
      { id: "med1", name: "دوا", quantity: 1, dailyRate: 1, isMedicine: true },
    ],
    DAY_NOW.getTime(),
  );
  assertEquals(stock.predictions.length, 1);
  assertEquals(stock.predictions[0].kind, "stockout");
  assertEquals(stock.predictions[0].numericMetric.unit, "days");
  assert(stock.predictions[0].text.includes("حليب"));

  const bills = predictRisingBillDeltas([
    { id: "b1", title: "كهربا", currentAmount: 650, priorAmounts: [400, 420, 410] },
    { id: "b2", title: "مياه", currentAmount: 105, priorAmounts: [100, 100, 100] },
  ]);
  assertEquals(bills.predictions.length, 1);
  assertEquals(bills.predictions[0].kind, "bill_delta");
  assertEquals(bills.predictions[0].numericMetric.baseline, 410);
  assertEquals(bills.predictions[0].numericMetric.delta, 240);

  const routines = predictBrokenRoutines([
    { key: "weekly_market", label: "طلبات الأسبوع", kind: "routine", expectedEveryDays: 7, daysSinceLast: 12, occurrences: 5 },
  ]);
  assertEquals(routines.predictions.length, 1);
  assertEquals(routines.predictions[0].kind, "broken_routine");
  assertEquals(routines.predictions[0].numericMetric.value, 5);
});

Deno.test("4.28: delegates low-confidence findings to askWhenUnsure instead of asserting predictions", () => {
  const plan = planWeeklyDigest({
    now: DAY_NOW,
    timeZone: "Africa/Cairo",
    stockItems: [
      { id: "s_low", name: "زيت", quantity: 2, priorDaily: 0.5, confidence: 0.42 },
    ],
    bills: [
      { id: "b_low", title: "غاز", currentAmount: 300, priorAmounts: [150] }, // تاريخ قليل => ثقة < 0.65
    ],
  });
  assertEquals(plan.predictions.length, 0);
  assert(plan.delegatedQuestion !== null);
  assert(plan.delegatedQuestion.question.endsWith("؟"));
  assert(plan.messages.some((m) => m.kind === "unsure"));

  // لو نفس السؤال متسجل في الذاكرة قبل كده مايتسألش تاني
  const alreadyResolved = planWeeklyDigest({
    now: DAY_NOW,
    timeZone: "Africa/Cairo",
    stockItems: [{ id: "s_low", name: "زيت", quantity: 2, priorDaily: 0.5, confidence: 0.42 }],
    memories: [{ scope: "unsure_resolved", note: "[topic:stockout_uncertain:s_low] لسه مكفي" }],
  });
  assertEquals(alreadyResolved.delegatedQuestion, null);
});

Deno.test("4.28: emits at most 1 fresh weekly idea per ISO week", () => {
  const week = isoWeekKey(DAY_NOW);
  const idea1 = pickFreshWeeklyIdea({
    weekKey: week,
    spending: [
      { category: "مطاعم", weeklyAverage: 800 },
      { category: "ترفيه", weeklyAverage: 400 },
    ],
  });
  assert(idea1 !== null);
  assertEquals(idea1.category, "مطاعم");
  assertEquals(idea1.estimatedWeeklySaving, 120);

  // نفس الأسبوع اتبعتت فيه فكرة قبل كده => مفيش فكرة تانية
  const idea2 = pickFreshWeeklyIdea({
    weekKey: week,
    spending: [{ category: "مطاعم", weeklyAverage: 800 }],
    recentIdeaWeeks: [week],
  });
  assertEquals(idea2, null);
});

Deno.test("4.28: respects attention cap (4.2) and quiet hours (4.9)", () => {
  const baseInput = {
    timeZone: "Africa/Cairo",
    sleepBed: "23:00",
    sleepWake: "07:00",
    stockItems: [{ id: "i1", name: "عيش", quantity: 2, dailyRate: 1, confidence: 0.85 }],
    spending: [{ category: "مطاعم", weeklyAverage: 600 }],
  };

  // في ساعات الهدوء: quiet=true و messages فاضية
  const duringQuiet = planWeeklyDigest({ ...baseInput, now: QUIET_NOW, capLeft: 5 });
  assertEquals(duringQuiet.quiet, true);
  assertEquals(duringQuiet.messages, []);

  // سقف الانتباه خلص (capLeft = 0): capped=true و messages فاضية
  const whenCapped = planWeeklyDigest({ ...baseInput, now: DAY_NOW, capLeft: 0 });
  assertEquals(whenCapped.capped, true);
  assertEquals(whenCapped.messages, []);

  // خانة واحدة باقية في السقف: رسالة واحدة بالكتير
  const oneSlot = planWeeklyDigest({ ...baseInput, now: DAY_NOW, capLeft: 1 });
  assertEquals(oneSlot.messages.length, 1);

  // بره ساعات الهدوء ومع سقف كافي: توقع + فكرة واحدة
  const ok = planWeeklyDigest({ ...baseInput, now: DAY_NOW, capLeft: 5 });
  assertEquals(ok.quiet, false);
  assertEquals(ok.capped, false);
  assertEquals(ok.messages.length, 2);
  assert(weeklyCandidates(ok).length >= 2);
});

Deno.test("4.28: runWeeklyPredictor skips when flag OFF, skips minors, and sends within guards when ON", async () => {
  const prev = Deno.env.get("ZAD_WEEKLY_PREDICT");
  Deno.env.delete("ZAD_WEEKLY_PREDICT");
  try {
    const offRes = await runWeeklyPredictor({} as never, async () => "sent", DAY_NOW);
    assertEquals(offRes.flagOff, true);
    assertEquals(offRes.sent, 0);

    Deno.env.set("ZAD_WEEKLY_PREDICT", "1");
    type Row = Record<string, unknown>;
    const tables: Record<string, Row[]> = {
      zad_users: [
        { id: "u1", country: "EG", timezone: "Africa/Cairo", sleep_bed: "23:00", sleep_wake: "07:00" },
        { id: "kid1", country: "EG", timezone: "Africa/Cairo", sleep_bed: "23:00", sleep_wake: "07:00" },
      ],
      zad_attention_sends: [],
      zad_memory: [],
      zad_inventory: [{ id: "inv1", user_id: "u1", item_name: "لبن", quantity: 2, restock_mode: "staple", restock_cycle_days: 4 }],
      zad_obligations: [{ id: "obl1", user_id: "u1", title: "كهربا", amount: 300, active: true }],
      zad_subscriptions: [],
      zad_transactions: [
        { user_id: "u1", amount: 500, is_expense: true, category: "فواتير", title: "كهربا", created_at: daysAgo(2) },
        { user_id: "u1", amount: 800, is_expense: true, category: "مطاعم", title: "غدا", created_at: daysAgo(3) },
      ],
      zad_insights: [],
    };
    const sb = {
      from: (table: string) => {
        const filters: Array<(r: Row) => boolean> = [];
        let single = false;
        const b: Record<string, unknown> = {};
        for (const m of ["select", "order", "limit", "gte", "lte", "or", "not"]) b[m] = () => b;
        b.is = (c: string, v: unknown) => (filters.push((r) => (r[c] ?? null) === v), b);
        b.eq = (c: string, v: unknown) => (filters.push((r) => r[c] === v), b);
        b.in = (c: string, vs: unknown[]) => (filters.push((r) => vs.includes(r[c])), b);
        b.maybeSingle = () => (single = true, b);
        b.insert = (row: Row) => {
          (tables[table] ??= []).push(row);
          return Promise.resolve({ data: [row], error: null });
        };
        let from = 0, to = Infinity;
        b.range = (a: number, z: number) => (from = a, to = z, b);
        b.then = (ok: (v: unknown) => unknown) => {
          const hit = (tables[table] ?? []).filter((r) => filters.every((f) => f(r)));
          return ok({ data: single ? hit[0] ?? null : hit.slice(from, to + 1), error: null });
        };
        return b;
      },
      rpc: (fn: string, args?: Record<string, unknown>) => {
        if (fn === "zad_active_user_ids") return { range: (a: number, z: number) => Promise.resolve({ data: ["u1", "kid1"].slice(a, z + 1), error: null }) };
        if (fn === "zad_is_minor_user") return Promise.resolve({ data: args?.p_who === "kid1", error: null });
        return Promise.resolve({ data: null, error: null });
      },
    };

    const pushed: Array<{ uid: string; title: string; body: string }> = [];
    // deno-lint-ignore no-explicit-any
    const res = await runWeeklyPredictor(sb as any, async (uid, title, body) => {
      pushed.push({ uid, title, body });
      return "sent";
    }, DAY_NOW);

    assertEquals(res.users, 2);
    assert(res.sent >= 1);
    assertEquals(pushed.every((p) => p.uid === "u1"), true);
    assert(tables.zad_attention_sends.length >= 1);
  } finally {
    if (prev === undefined) Deno.env.delete("ZAD_WEEKLY_PREDICT");
    else Deno.env.set("ZAD_WEEKLY_PREDICT", prev);
  }
});
