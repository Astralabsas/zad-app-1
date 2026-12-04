import { assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";
import { fastingHoldUntil } from "./shared.ts";

const HOLD = { alert_hold_from: "04:30:00", alert_hold_to: "18:15:00", alert_hold_until: "2027-02-20" };
const at = (iso: string) => Date.parse(iso);

Deno.test("a proactive alert waits for maghrib on a fasting day", () => {
  const until = fastingHoldUntil("predicted_shortage", "Africa/Cairo", at("2027-02-10T10:00:00Z"), HOLD);
  assertEquals(Date.parse(until!), at("2027-02-10T16:15:00Z"));
});

Deno.test("outside the window, after the last day, or with no window nothing waits", () => {
  for (const now of ["2027-02-10T17:00:00Z", "2027-02-10T01:00:00Z", "2027-02-21T10:00:00Z"]) {
    assertEquals(fastingHoldUntil("restock_link", "Africa/Cairo", at(now), HOLD), null);
  }
  assertEquals(fastingHoldUntil("restock_link", "Africa/Cairo", at("2027-02-10T10:00:00Z"), null), null);
});

Deno.test("medicine, the customer's own reminder and the bank alarm never wait", () => {
  for (const kind of ["med_followup", "reminder", "", "listener_gap_alert"]) {
    assertEquals(fastingHoldUntil(kind, "Africa/Cairo", at("2027-02-10T10:00:00Z"), HOLD), null);
  }
});
