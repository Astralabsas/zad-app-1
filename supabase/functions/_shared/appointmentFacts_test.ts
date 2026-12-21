import { assertEquals } from "jsr:@std/assert@1";
import { appointmentFacts } from "./appointmentFacts.ts";

Deno.test("appointmentFacts - filter each rule", () => {
  const now = new Date("2026-01-01T10:00:00Z").getTime();
  const rows = [
    { title: "Valid", starts_at: "2026-01-01T11:00:00Z", status: "upcoming" },
    { title: "Wrong Status", starts_at: "2026-01-01T11:00:00Z", status: "busy" },
    { title: "Private", starts_at: "2026-01-01T11:00:00Z", status: "upcoming", private: true },
    { title: "Past", starts_at: "2026-01-01T09:59:59Z", status: "upcoming" },
    { title: "Too Far", starts_at: "2026-01-15T10:00:01Z", status: "upcoming" },
  ];
  const result = appointmentFacts(rows, now);
  assertEquals(result.length, 1);
  assertEquals(result[0].note.startsWith("Valid"), true);
});

Deno.test("appointmentFacts - 14-day boundary", () => {
  const now = new Date("2026-01-01T00:00:00Z").getTime();
  const boundary = new Date(now + 14 * 24 * 60 * 60 * 1000).toISOString();
  const rows = [{ title: "Boundary", starts_at: boundary, status: "upcoming" }];
  const result = appointmentFacts(rows, now);
  assertEquals(result.length, 1);
});

Deno.test("appointmentFacts - Cairo time shift", () => {
  const now = new Date("2026-01-05T20:00:00Z").getTime();
  // 2026-01-05 22:30 UTC -> 2026-01-06 00:30 Cairo
  const rows = [{ title: "Shift", starts_at: "2026-01-05T22:30:00Z", status: "upcoming" }];
  const result = appointmentFacts(rows, now);
  assertEquals(result[0].note, "Shift يوم 06/01 الساعة 00:30");
});

Deno.test("appointmentFacts - order and max", () => {
  const now = new Date("2026-01-01T00:00:00Z").getTime();
  const rows = [
    { title: "Later", starts_at: "2026-01-02T10:00:00Z", status: "upcoming" },
    { title: "Earlier", starts_at: "2026-01-01T10:00:00Z", status: "upcoming" },
    { title: "Middle", starts_at: "2026-01-01T15:00:00Z", status: "upcoming" },
  ];
  const result = appointmentFacts(rows, now, 2);
  assertEquals(result.length, 2);
  assertEquals(result[0].note.startsWith("Earlier"), true);
  assertEquals(result[1].note.startsWith("Middle"), true);
});

Deno.test("appointmentFacts - Cairo summer time is UTC+3", () => {
  const now = Date.parse("2026-07-01T00:00:00Z");
  const r = appointmentFacts([{ title: "دكتور", starts_at: "2026-07-02T09:00:00Z", status: "upcoming" }], now);
  assertEquals(r[0].note, "دكتور يوم 02/07 الساعة 12:00");
});
