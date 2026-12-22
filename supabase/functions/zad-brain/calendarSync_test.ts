import { assertEquals } from "jsr:@std/assert";
import { calendarIntentKey, calendarRowId, parseEpoch, planCalendarSync, validateCalendarEvents, type ExistingCalendarRow } from "./calendarSync.ts";

const NOW = Date.UTC(2026, 11, 22, 10);
const H = 3_600_000;
const withIds = (e: ReturnType<typeof validateCalendarEvents>) => e.map((x) => ({ ...x, id: x.ref }));
const row = (id: string, _ref: string, at: number, title = "Dentist", place: string | null = null): ExistingCalendarRow =>
  ({ id, title, starts_at: new Date(at).toISOString(), place_label: place });

Deno.test("validate: drops bad refs, short titles, out-of-window times; truncates", () => {
  const ev = validateCalendarEvents([
    { ref: "a", title: "  Dentist  ", starts_at: NOW + H, location: "x".repeat(300) },
    { ref: "", title: "No ref", starts_at: NOW + H },
    { ref: "b", title: "x", starts_at: NOW + H },
    { ref: "c", title: "Too far", starts_at: NOW + 16 * 86_400_000 },
    { ref: "d", title: "Too old", starts_at: NOW - 2 * 86_400_000 },
    { ref: "e", title: "NaN", starts_at: "soon" },
    { ref: "a", title: "dup", starts_at: NOW + H },
    { ref: "f", title: "y".repeat(200), starts_at: NOW + H },
  ], NOW);
  assertEquals(ev.map((e) => e.ref), ["a", "f"]);
  assertEquals(ev[0].title, "Dentist");
  assertEquals(ev[0].location?.length, 120);
  assertEquals(ev[1].title.length, 160);
});

Deno.test("validate: caps at 200 and survives non-arrays", () => {
  const many = Array.from({ length: 300 }, (_, i) => ({ ref: `r${i}`, title: "Event", starts_at: NOW + H }));
  assertEquals(validateCalendarEvents(many, NOW).length, 200);
  assertEquals(validateCalendarEvents(null, NOW), []);
});

Deno.test("plan: new ref inserts, unchanged row does nothing", () => {
  const inc = withIds(validateCalendarEvents([{ ref: "a", title: "Dentist", starts_at: NOW + H }, { ref: "n", title: "New one", starts_at: NOW + 2 * H }], NOW));
  const p = planCalendarSync([row("a", "a", NOW + H)], inc, NOW);
  assertEquals(p.inserts.map((e) => e.ref), ["n"]);
  assertEquals(p.updates, []);
  assertEquals(p.cancels, []);
});

Deno.test("plan: only changed fields are patched", () => {
  const inc = withIds(validateCalendarEvents([{ ref: "a", title: "Dentist", starts_at: NOW + 3 * H, location: "Clinic" }], NOW));
  const p = planCalendarSync([row("a", "a", NOW + H)], inc, NOW);
  assertEquals(p.updates, [{ id: "a", patch: { starts_at: new Date(NOW + 3 * H).toISOString(), place_label: "Clinic" } }]);
});

Deno.test("plan: empty incoming cancels future rows, never past ones", () => {
  const p = planCalendarSync([row("f", "f", NOW + H), row("p", "p", NOW - H)], [], NOW);
  assertEquals(p.cancels, ["f"]);
});

Deno.test("calendarRowId: stable, v4-shaped, differs per user and ref", async () => {
  const a = await calendarRowId("u1", "7:1000");
  assertEquals(a, await calendarRowId("u1", "7:1000"));
  assertEquals(/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/.test(a), true);
  assertEquals(a === await calendarRowId("u2", "7:1000"), false);
  assertEquals(a === await calendarRowId("u1", "7:2000"), false);
});

Deno.test("calendarIntentKey: same epoch same key, new epoch new key, short enough", async () => {
  const id = await calendarRowId("u1", "7:1000");
  const k = await calendarIntentKey(id, "2026-12-22T10:00:00Z", { a: 1 });
  assertEquals(k, await calendarIntentKey(id, "2026-12-22T10:00:00Z", { a: 1 }));
  assertEquals(k === await calendarIntentKey(id, "2026-12-23T10:00:00Z", { a: 1 }), false);
  assertEquals(k === await calendarIntentKey(id, "2026-12-22T10:00:00Z", { a: 2 }), false);
  assertEquals(k.length <= 80, true);
});

Deno.test("parseEpoch: only real times", () => {
  assertEquals(parseEpoch("2026-12-22T10:00:00Z"), "2026-12-22T10:00:00Z");
  assertEquals(parseEpoch("nope"), null);
  assertEquals(parseEpoch(undefined), null);
});
