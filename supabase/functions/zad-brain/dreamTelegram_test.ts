import { assert, assertEquals } from "jsr:@std/assert@1";
import { dreamDue, dreamLine, localDay } from "./dreamTelegram.ts";

Deno.test("no transactions, no dream; the biggest expense is named", () => {
  assertEquals(dreamLine([]), null);
  assertEquals(dreamLine([{ amount: 50, is_expense: false, title: "راتب" }, { amount: 9, is_expense: true, title: "" }]), null);
  const l = dreamLine([{ amount: 20, is_expense: true, title: "قهوة" }, { amount: 300, is_expense: true, title: "كارفور" }, { amount: 999, is_expense: true, title: "تحويل", transfer_to: "x" }], () => 0)!;
  assert(l.includes("«كارفور»") && !l.includes("قهوة") && !l.includes("تحويل"));
});

Deno.test("window 9:00-11:59, once a day, not if the app was opened since 05:00", () => {
  const base = { toldToday: false, lastSeenMs: null, fiveMs: 1000 };
  assertEquals([8, 9, 11, 12].map((hour) => dreamDue({ ...base, hour })), [false, true, true, false]);
  assertEquals(dreamDue({ ...base, hour: 10, toldToday: true }), false);
  assertEquals(dreamDue({ ...base, hour: 10, lastSeenMs: 1000 }), false);
  assertEquals(dreamDue({ ...base, hour: 10, lastSeenMs: 999 }), true);
});

Deno.test("local day uses the account zone", () => {
  const now = new Date("2027-01-01T10:00:00Z"); // 13:00 in Riyadh, 12:00 in Cairo
  assertEquals(localDay(now, "Asia/Riyadh").date, "2027-01-01");
  assertEquals(localDay(now, "Asia/Riyadh").startMs, Date.parse("2026-12-31T21:00:00Z"));
  assertEquals(localDay(now, "Asia/Riyadh", 1).startMs, Date.parse("2026-12-30T21:00:00Z"));
});
