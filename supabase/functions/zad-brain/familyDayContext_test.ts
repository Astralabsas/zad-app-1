import { assertEquals } from "jsr:@std/assert@1";
import { busyFromAskReply } from "./familyDayContext.ts";

Deno.test("explicit hour range in a busy reply becomes a quiet block", () => {
  assertEquals(busyFromAskReply("done", "مشغولة من 10 لـ 2"), [{ startMin: 600, endMin: 840, reason: "quiet" }]);
  assertEquals(busyFromAskReply("done", "مشغولة من 10 لـ2 عشان مقابلة"), [{ startMin: 600, endMin: 840, reason: "quiet" }]);
  assertEquals(busyFromAskReply("done", "عندي شغل من 14:00 لـ 16:00"), [{ startMin: 840, endMin: 960, reason: "quiet" }]);
});

Deno.test("PM hour range and Arabic digits parse to the right minutes", () => {
  assertEquals(busyFromAskReply("done", "عندي شغل من 3 لـ 5 العصر"), [{ startMin: 900, endMin: 1020, reason: "quiet" }]);
  assertEquals(busyFromAskReply("done", "مشغول من ١٠ لـ ٢"), [{ startMin: 600, endMin: 840, reason: "quiet" }]);
  assertEquals(busyFromAskReply("done", "مشغولة من ٩ الصبح لـ ١٢ الظهر"), [{ startMin: 540, endMin: 720, reason: "quiet" }]);
});

Deno.test("single busy hour becomes a 60-minute quiet block", () => {
  assertEquals(busyFromAskReply("done", "مشغولة الساعة 5"), [{ startMin: 1020, endMin: 1080, reason: "quiet" }]);
  assertEquals(busyFromAskReply("done", "عندي شغل الساعة 4 العصر"), [{ startMin: 960, endMin: 1020, reason: "quiet" }]);
});

Deno.test("declined or full-day refusal blocks the whole day as rest", () => {
  assertEquals(busyFromAskReply("done", "لأ مش هقدر النهارده"), [{ startMin: 0, endMin: 1440, reason: "rest" }]);
  assertEquals(busyFromAskReply("done", "لأ مش فاضية النهارده"), [{ startMin: 0, endMin: 1440, reason: "rest" }]);
  assertEquals(busyFromAskReply("declined", "آسف"), [{ startMin: 0, endMin: 1440, reason: "rest" }]);
});

Deno.test("free or neutral replies produce no busy blocks", () => {
  assertEquals(busyFromAskReply("done", "أيوه فاضي"), []);
  assertEquals(busyFromAskReply("done", "تمام هجيبه"), []);
  assertEquals(busyFromAskReply("done", "بكرة أروح من 10 لـ 2 عادي"), []);
  assertEquals(busyFromAskReply("done", ""), []);
});

Deno.test("everyday non-busy sentences never trigger a busy block", () => {
  for (const s of [
    "أيوه أقدر أروح الساعة 5",
    "تمام هجيب اللبن من 10 لـ 12",
    "الحمد لله وصلت البيت الساعة 3",
    "الأولاد رجعوا من المدرسة الساعة 2",
    "الأكل جاهز الساعة 6 العصر",
    "تمام هشوفك بليل",
    "لا شكرًا كله تمام",
    "مش عارف لسه، هقولك بعدين",
    "ممكن أعدي عليها الساعة 4",
    "فاضية طول اليوم النهارده",
  ]) {
    assertEquals(busyFromAskReply("done", s), [], s);
  }
});
