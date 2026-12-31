import { assertEquals } from "jsr:@std/assert@1";
import { localStamp } from "./shared.ts";

Deno.test("an appointment reaches the model in the account's own hour, and is still the same instant", () => {
  const at = "2027-01-01T08:00:00+00:00";
  assertEquals(localStamp(at, "Africa/Cairo"), "2027-01-01T10:00:00+02:00");
  assertEquals(localStamp(at, "Asia/Kolkata"), "2027-01-01T13:30:00+05:30");
  assertEquals(localStamp("2027-01-01T01:15:00Z", "America/New_York"), "2026-12-31T20:15:00-05:00");
  assertEquals(localStamp("2027-07-01T07:00:00Z", "Africa/Cairo"), "2027-07-01T10:00:00+03:00"); // summer time
  assertEquals(Date.parse(String(localStamp(at, "Asia/Riyadh"))), Date.parse(at));
  assertEquals(localStamp(null, "Africa/Cairo"), null);
  assertEquals(localStamp("bad", "Africa/Cairo"), "bad");
});
