import { assertEquals } from "jsr:@std/assert@1";
import { buildFamilyDay, type DayAppt, type DayInput } from "./familyDay.ts";

const appt = (id: string, starts_at: string, kind: string | null = null, expected_cost: number | null = null): DayAppt =>
  ({ id, title: id, kind, starts_at, for_person: null, expected_cost });
const build = (over: Partial<DayInput>) =>
  buildFamilyDay({
    familyId: "f", me: "me", day: "2026-12-20", timeZone: "Africa/Cairo",
    appts: [], trips: [], drivers: [], available: null, currency: "EGP", ...over,
  });

Deno.test("UTC becomes the account's local day and minutes", () => {
  const p = build({ appts: [appt("a", "2026-12-20T15:00:00Z"), appt("next-day", "2026-12-20T22:30:00Z")] });
  assertEquals(p.tasks.map((t) => [t.id, t.startMin, t.endMin]), [["appt:a", 1020, 1080]]);
});

Deno.test("medical and work stay put, an outing may move", () => {
  const p = build({ appts: [appt("m", "2026-12-20T08:00:00Z", "medical"), appt("w", "2026-12-20T09:00:00Z", "work"), appt("o", "2026-12-20T10:00:00Z", "personal")] });
  assertEquals(p.tasks.map((t) => [t.priorityTier, t.reschedulable]), [["fixed_critical", false], ["work_commitment", false], ["routine_outing", true]]);
});

Deno.test("a trip needs a driver and is never the caller's own time", () => {
  const p = build({ trips: [{ id: "t", title: "مدرسة", at: "2026-12-20T05:00:00Z", staff_id: "d" }], drivers: [{ id: "d", label: " " }] });
  assertEquals([p.tasks[0].ownerUserId, p.tasks[0].needsDriver, p.tasks[0].endMin - p.tasks[0].startMin], ["trip:t", true, 45]);
  assertEquals(p.resources[0].name, "السواق");
});

Deno.test("budget: unknown never clashes, negative is zero", () => {
  const appts = [appt("a", "2026-12-20T08:00:00Z", null, 300), appt("b", "2026-12-20T11:00:00Z", null, 50)];
  assertEquals(build({ appts }).budgetHeadroom, 350);
  assertEquals(build({ appts, available: -20 }).budgetHeadroom, 0);
  assertEquals(build({ appts, available: 100 }).budgetHeadroom, 100);
});

Deno.test("the day ends at midnight and a bad date is left out", () => {
  const p = build({ appts: [appt("late", "2026-12-20T21:30:00Z"), appt("bad", "soon"), appt("too-late", "2026-12-20T21:59:00Z")] });
  assertEquals(p.tasks.map((t) => [t.id, t.startMin, t.endMin]), [["appt:late", 1410, 1440]]);
});
