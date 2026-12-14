import { assertEquals } from "jsr:@std/assert@1";
import { DEFAULT_ROUTE_MIN, wakeTime } from "./wakeAlarm.ts";

const U = 7 * 60;
Deno.test("day off: no appointment, no dose ⇒ usual", () => {
  assertEquals(wakeTime({ usualWake: U }), { minutes: U, reason: "usual" });
});
Deno.test("8:00 appointment, 30-min route ⇒ 6:45", () => {
  assertEquals(wakeTime({ usualWake: U, firstAppt: 8 * 60, routeMin: 30 }), { minutes: 6 * 60 + 45, reason: "appointment" });
});
Deno.test("default route used when none given", () => {
  assertEquals(wakeTime({ usualWake: U, firstAppt: 8 * 60 }).minutes, 8 * 60 - DEFAULT_ROUTE_MIN - 45);
});
Deno.test("late appointment never wakes later than usual", () => {
  assertEquals(wakeTime({ usualWake: U, firstAppt: 14 * 60 }).reason, "usual");
});
Deno.test("dose-only before usual wake ⇒ dose minus buffer; later dose ignored", () => {
  assertEquals(wakeTime({ usualWake: U, doses: [6 * 60] }), { minutes: 5 * 60 + 50, reason: "dose" });
  assertEquals(wakeTime({ usualWake: U, doses: [9 * 60] }).reason, "usual");
});
Deno.test("earliest of appointment and dose wins; floor at 4:00", () => {
  assertEquals(wakeTime({ usualWake: U, firstAppt: 5 * 60, doses: [6 * 60] }).minutes, 4 * 60);
});
