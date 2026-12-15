import { assertEquals } from "jsr:@std/assert@1";
import { awareLine, buildCandidates, hourIn } from "./awareWiring.ts";

const now = new Date("2026-12-15T10:00:00Z");
const ctx = { nowHour: 12, sleepFrom: 23, sleepTo: 7, capLeft: 5, saidKeys: [] as string[], mutedKinds: [] };
const med = { id: "m1", name: "بنادول", remaining_quantity: 5, daily_dose_count: 2, units_per_dose: 1 };

Deno.test("low medicine becomes a health candidate; plenty does not", () => {
  const c = buildCandidates([], [], [med, { ...med, id: "m2", remaining_quantity: 100 }], now);
  assertEquals(c.map((x) => x.key), ["health:low_med:m1"]);
});
Deno.test("clash inside 48h becomes a schedule candidate, outside does not", () => {
  const a = (id: string, at: string) => ({ id, title: id, starts_at: at, kind: "other", for_person: "x" });
  const near = buildCandidates([a("1", "2026-12-16T09:00:00Z"), a("2", "2026-12-16T09:30:00Z")], [], [], now);
  assertEquals(near.length, 1);
  assertEquals(near[0].kind, "schedule");
  assertEquals(buildCandidates([a("1", "2026-12-25T09:00:00Z"), a("2", "2026-12-25T09:30:00Z")], [], [], now), []);
});
Deno.test("send/skip: sends one neutral question; skips when said, asleep or capped", () => {
  const c = buildCandidates([], [], [med], now);
  assertEquals(awareLine(c, ctx)?.text.endsWith("تحب نرتّبها؟"), true);
  assertEquals(awareLine(c, { ...ctx, saidKeys: ["health:low_med:m1"] }), null);
  assertEquals(awareLine(c, { ...ctx, capLeft: 0 }), null);
  // asleep: only urgent health (>=0.9) passes; 2 days left is 0.6 urgency
  assertEquals(awareLine(c, { ...ctx, nowHour: 2 }), null);
  assertEquals(awareLine([], ctx), null);
});
Deno.test("hourIn uses the user's timezone", () => assertEquals(hourIn("Africa/Cairo", now), 12));
Deno.test("care nudge becomes a health candidate", () => {
  const c = buildCandidates([], [], [], now, { title: "t", body: "تحب تسجّل آخر قياس؟ اسأل دكتورك." });
  assertEquals(c.length, 1);
  assertEquals(c[0].kind, "health");
});

import { doubtCandidate, moneyForesight, moneyOddities } from "./awareWiring.ts";
const tx = (daysAgo: number, amount: number, category = "طعام", is_expense = true) => ({ amount, is_expense, category, created_at: new Date(now.getTime() - daysAgo * 86_400_000).toISOString() });
Deno.test("4.23: weekly spike becomes one money question; asked key or normal week stays quiet", () => {
  const t = [tx(1, 400), tx(10, 100), tx(17, 100), tx(24, 100), tx(31, 100)];
  const o = moneyOddities(t, now);
  const c = doubtCandidate(o, []);
  assertEquals(c.length, 1);
  assertEquals(c[0].kind, "money");
  assertEquals(doubtCandidate(o, [c[0].key.slice(6)]), []);
  assertEquals(doubtCandidate(moneyOddities([tx(1, 100), tx(10, 100), tx(17, 100), tx(24, 100), tx(31, 100)], now), []), []);
});
Deno.test("4.28: falling balance gives one foresight line; flat or rising gives none", () => {
  const spend = Array.from({ length: 21 }, (_, i) => tx(i, 50));
  const c = moneyForesight(spend, 300, now);
  assertEquals(c.length, 1);
  assertEquals(c[0].key, "foresee:money:2026-12");
  assertEquals(moneyForesight([], 300, now), []);
  assertEquals(moneyForesight(Array.from({ length: 21 }, (_, i) => tx(i, 50, "راتب", false)), 300, now), []);
  assertEquals(moneyForesight(spend, NaN, now), []);
});

Deno.test("4.23: a drop in a category's spending is never asked about", () => {
  const now = new Date("2026-12-15T12:00:00Z");
  const at = (d: number) => new Date(now.getTime() - d * 86_400_000).toISOString();
  const tx = [8, 15, 22, 29].map((d) => ({ amount: 500, is_expense: true, created_at: at(d), category: "أكل" }));
  assertEquals(moneyOddities([...tx, { amount: 50, is_expense: true, created_at: at(1), category: "أكل" }], now), []);
});

import { gapCandidate, paydayCandidate } from "./awareWiring.ts";
Deno.test("4.29/4.18: payday gives one line; unnamed non-payday income gives one question", () => {
  const inc = (d: number, amount: number, extra = {}) => ({ ...tx(d, amount, "", false), ...extra });
  const hist = [inc(40, 8000, { category: "راتب" }), inc(70, 8000, { category: "راتب" })];
  const pay = paydayCandidate([...hist, inc(1, 8000, { category: "راتب" })], 15, null, now);
  assertEquals(pay.length, 1);
  assertEquals(pay[0].key, `payday:${inc(1, 1).created_at.slice(0, 10)}`);
  assertEquals(paydayCandidate(hist, 15, null, now), []);
  const g = gapCandidate([inc(1, 300)], null, now);
  assertEquals(g.length, 1);
  assertEquals(g[0].key.startsWith("gap:"), true);
  assertEquals(gapCandidate([inc(1, 300, { merchant_name: "ماما" })], null, now), []);
  assertEquals(gapCandidate([inc(1, 300)], inc(1, 1).created_at.slice(0, 10), now), []);
});
