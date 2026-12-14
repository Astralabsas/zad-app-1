import { assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";
import { BANK_PULSE_EVERY_MS, bankPulseName, bankWatchEnabled, shouldRecordBankPulse } from "./bankPulse.ts";

Deno.test("only the four states become an event name", () => {
  assertEquals(bankPulseName("stalled"), "bank.stalled");
  assertEquals(bankPulseName("off"), "bank.off");
  for (const s of ["backlog", "bg_delivered", "", "stalled; drop", undefined, 5]) assertEquals(bankPulseName(s), null, String(s));
});

Deno.test("the same name is recorded once per window", () => {
  const now = 10 * BANK_PULSE_EVERY_MS;
  assertEquals(shouldRecordBankPulse(null, now), true);
  assertEquals(shouldRecordBankPulse(now - 1000, now), false);
  assertEquals(shouldRecordBankPulse(now - BANK_PULSE_EVERY_MS, now), true);
});

Deno.test("the flag is off unless it is exactly 1", () => {
  const was = Deno.env.get("ZAD_BANK_WATCH");
  try {
    Deno.env.delete("ZAD_BANK_WATCH");
    assertEquals(bankWatchEnabled(), false);
    Deno.env.set("ZAD_BANK_WATCH", "true");
    assertEquals(bankWatchEnabled(), false);
    Deno.env.set("ZAD_BANK_WATCH", "1");
    assertEquals(bankWatchEnabled(), true);
  } finally {
    if (was === undefined) Deno.env.delete("ZAD_BANK_WATCH"); else Deno.env.set("ZAD_BANK_WATCH", was);
  }
});
