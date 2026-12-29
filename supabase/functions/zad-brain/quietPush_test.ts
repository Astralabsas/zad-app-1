import { assertEquals } from "jsr:@std/assert@1";
import { DEFAULT_QUIET } from "./shared.ts";
import { isUrgentPush, shouldSendQuiet } from "./quietPush.ts";

// 2026-12-14 21:30Z = 23:30 Cairo (UTC+2), 12:30 Los Angeles.
const T = Date.UTC(2026, 11, 14, 21, 30);
Deno.test("quiet: inside the window crossing midnight is silent", () => {
  assertEquals(shouldSendQuiet(T, "Africa/Cairo", DEFAULT_QUIET), true);
  assertEquals(shouldSendQuiet(Date.UTC(2026, 11, 15, 3, 0), "Africa/Cairo", DEFAULT_QUIET), true); // 05:00
});
Deno.test("quiet: outside the window rings", () => {
  assertEquals(shouldSendQuiet(Date.UTC(2026, 11, 15, 6, 0), "Africa/Cairo", DEFAULT_QUIET), false); // 08:00
});
Deno.test("quiet: follows the account time zone", () => {
  assertEquals(shouldSendQuiet(T, "America/Los_Angeles", DEFAULT_QUIET), false);
});
Deno.test("quiet: the user's own window wins", () => {
  assertEquals(shouldSendQuiet(T, "Africa/Cairo", { start: 1, end: 8 }), false);
});
Deno.test("quiet: urgent always rings", () => {
  assertEquals(shouldSendQuiet(T, "Africa/Cairo", DEFAULT_QUIET, { moment: "dose_due" }), false);
  assertEquals(shouldSendQuiet(T, "Africa/Cairo", DEFAULT_QUIET, { moment: "urgent_sos_unacked" }), false);
  assertEquals(shouldSendQuiet(T, "Africa/Cairo", DEFAULT_QUIET, { route: "glucose" }), false);
  assertEquals(shouldSendQuiet(T, "Africa/Cairo", DEFAULT_QUIET, undefined, true), false);
  assertEquals(isUrgentPush({ moment: "morning_greeting" }), false);
});
Deno.test("quiet: a reminder the customer set rings at night, an hourly one does not", () => {
  assertEquals(shouldSendQuiet(T, "Africa/Cairo", DEFAULT_QUIET, { moment: "appointment_soon", recurrence: "once" }), false);
  assertEquals(shouldSendQuiet(T, "Africa/Cairo", DEFAULT_QUIET, { moment: "appointment_soon", recurrence: "daily" }), false);
  assertEquals(shouldSendQuiet(T, "Africa/Cairo", DEFAULT_QUIET, { moment: "appointment_soon", recurrence: "hourly" }), true);
});
