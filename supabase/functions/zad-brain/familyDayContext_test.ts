import { assertEquals } from "jsr:@std/assert@1";
import { asksAvailability, busyFromAskReply, replyTargetDay } from "./familyDayContext.ts";

const ASKED = "2026-12-29";
const TOMORROW = "2026-12-30";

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

Deno.test("Claude's 23-reply review table", () => {
  assertEquals(
    busyFromAskReply("done", "مش فاضية غير من 4 لـ 6"),
    [{ startMin: 0, endMin: 960, reason: "quiet" }, { startMin: 1080, endMin: 1440, reason: "quiet" }],
  );
  assertEquals(busyFromAskReply("done", "مقدرش قبل الساعة 5"), [{ startMin: 0, endMin: 1020, reason: "quiet" }]);
  assertEquals(busyFromAskReply("done", "ما ينفعش قبل خمسة"), [{ startMin: 0, endMin: 1020, reason: "quiet" }]);
  assertEquals(busyFromAskReply("done", "مشغولة لحد الساعة 3"), [{ startMin: 0, endMin: 900, reason: "quiet" }]);
  assertEquals(busyFromAskReply("done", "عندي شغل لحد 3"), [{ startMin: 0, endMin: 900, reason: "quiet" }]);
  assertEquals(busyFromAskReply("done", "ورايا دوام للساعة ٤"), [{ startMin: 0, endMin: 960, reason: "quiet" }]);
  assertEquals(busyFromAskReply("done", "مشغولة بعد الساعة 5"), [{ startMin: 1020, endMin: 1440, reason: "quiet" }]);
  assertEquals(busyFromAskReply("done", "عندي شغل من الساعة 5"), [{ startMin: 1020, endMin: 1440, reason: "quiet" }]);
  assertEquals(busyFromAskReply("done", "عندي وقت من 4 لـ 6"), []);
  assertEquals(busyFromAskReply("done", "لا خلاص هعدي عليه"), []);
  assertEquals(busyFromAskReply("done", "لا مش عايزة لبن"), []);
  assertEquals(busyFromAskReply("done", "لا الدوا مش ناقص"), []);
  assertEquals(busyFromAskReply("done", "مشغولة الصبح بس"), [{ startMin: 480, endMin: 720, reason: "quiet" }]);
  assertEquals(busyFromAskReply("done", "مشغول لين ٣"), [{ startMin: 0, endMin: 900, reason: "quiet" }]);
  assertEquals(busyFromAskReply("done", "ما اقدر عندي دوام من ٨ لين ٤"), [{ startMin: 480, endMin: 960, reason: "quiet" }]);
});

Deno.test("reply target day filters blocks to the planned day only", () => {
  assertEquals(replyTargetDay("لأ مش فاضية النهارده", "فاضية بكرة؟", ASKED), ASKED);
  assertEquals(replyTargetDay("مشغولة من 10 لـ 2", "فاضية بكرة؟", ASKED), TOMORROW);
  assertEquals(replyTargetDay("مشغولة من 10 لـ 2", "فاضية؟", ASKED), ASKED);

  assertEquals(busyFromAskReply("done", "لأ مش فاضية النهارده", { planDay: TOMORROW, askedDay: ASKED }), []);
  assertEquals(
    busyFromAskReply("done", "لأ مش فاضية النهارده", { planDay: ASKED, askedDay: ASKED }),
    [{ startMin: 0, endMin: 1440, reason: "rest" }],
  );
  assertEquals(
    busyFromAskReply("done", "لأ مش فاضية بكرة", { planDay: TOMORROW, askedDay: ASKED }),
    [{ startMin: 0, endMin: 1440, reason: "rest" }],
  );
  assertEquals(
    busyFromAskReply("done", "مشغولة من 10 لـ 2", { question: "فاضية بكرة؟", planDay: TOMORROW, askedDay: ASKED }),
    [{ startMin: 600, endMin: 840, reason: "quiet" }],
  );
});

Deno.test("bare no and declined count only when the question asks about availability", () => {
  assertEquals(asksAvailability("جبت اللبن؟"), false);
  assertEquals(asksAvailability("فاضية بكرة؟"), true);
  assertEquals(asksAvailability("تقدر تروح الصيدلية بكرة؟"), true);

  assertEquals(busyFromAskReply("done", "لأ", { question: "جبت اللبن؟", planDay: ASKED, askedDay: ASKED }), []);
  assertEquals(
    busyFromAskReply("done", "لأ", { question: "فاضية بكرة؟", planDay: TOMORROW, askedDay: ASKED }),
    [{ startMin: 0, endMin: 1440, reason: "rest" }],
  );
  assertEquals(busyFromAskReply("declined", "آسف", { question: "جبت اللبن؟", planDay: ASKED, askedDay: ASKED }), []);
  assertEquals(
    busyFromAskReply("declined", "آسف", { question: "تقدر تروح الصيدلية بكرة؟", planDay: TOMORROW, askedDay: ASKED }),
    [{ startMin: 0, endMin: 1440, reason: "rest" }],
  );
});

Deno.test("declined or explicit full-day refusal blocks the whole day as rest", () => {
  assertEquals(busyFromAskReply("done", "لأ مش هقدر النهارده"), [{ startMin: 0, endMin: 1440, reason: "rest" }]);
  assertEquals(busyFromAskReply("done", "لأ مش فاضية النهارده"), [{ startMin: 0, endMin: 1440, reason: "rest" }]);
  assertEquals(busyFromAskReply("declined", "آسف"), [{ startMin: 0, endMin: 1440, reason: "rest" }]);
});

Deno.test("free, neutral, and everyday sentences never trigger a busy block", () => {
  for (const s of [
    "أيوه فاضي",
    "تمام هجيبه",
    "بكرة أروح من 10 لـ 2 عادي",
    "",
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
    "عندي لبن في التلاجة الساعة 5",
    "الساعة 4 كويسة ليا",
    "لأ مش محتاج حاجة من الصيدلية",
  ]) {
    assertEquals(busyFromAskReply("done", s), [], s);
  }
});
