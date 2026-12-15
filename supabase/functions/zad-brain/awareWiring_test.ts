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
