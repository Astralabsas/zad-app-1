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

Deno.test("Claude's 4 root causes on non-table replies", () => {
  const qMed = "تقدر تجيب الدوا النهارده؟";
  const todayCtx = { question: qMed, planDay: ASKED, askedDay: ASKED };
  const tmrwCtx = { question: qMed, planDay: TOMORROW, askedDay: ASKED };

  // Cause 1: negated busy words must return [].
  for (const s of ["مش مشغولة", "مش مشغولة النهارده", "مو مشغول اليوم", "مش صعب هجيبه", "مفيش عندي شغل", "ما عندي دوام اليوم"]) {
    assertEquals(busyFromAskReply("done", s, todayCtx), [], s);
  }

  // Cause 2: multi-thought replies split before evaluating day and hours.
  assertEquals(
    busyFromAskReply("done", "مش هقدر النهارده ممكن بكرة", todayCtx),
    [{ startMin: 0, endMin: 1440, reason: "rest" }],
  );
  assertEquals(busyFromAskReply("done", "مش هقدر النهارده ممكن بكرة", tmrwCtx), []);
  assertEquals(busyFromAskReply("done", "مقدرش النهارده، بكرة ينفع", tmrwCtx), []);
  assertEquals(busyFromAskReply("done", "عندي شغل بس هعدي عليه", todayCtx), []);
  assertEquals(busyFromAskReply("done", "صعب شوية بس هحاول", todayCtx), []);
  assertEquals(
    busyFromAskReply("done", "مشغولة بس هخلص الساعة 4", todayCtx),
    [{ startMin: 0, endMin: 960, reason: "quiet" }],
  );
  assertEquals(
    busyFromAskReply("done", "أيوه هروح بس عندي شغل لحد ٣", todayCtx),
    [{ startMin: 0, endMin: 900, reason: "quiet" }],
  );

  // Cause 3: غير / إلا turns free hours around for single hours and periods too.
  assertEquals(
    busyFromAskReply("done", "مش فاضية غير بعد الساعة 5", todayCtx),
    [{ startMin: 0, endMin: 1020, reason: "quiet" }],
  );
  assertEquals(
    busyFromAskReply("done", "مش هقدر غير بعد ٦", todayCtx),
    [{ startMin: 0, endMin: 1080, reason: "quiet" }],
  );
  assertEquals(
    busyFromAskReply("done", "ما اقدر الا بعد المغرب", todayCtx),
    [{ startMin: 0, endMin: 1080, reason: "quiet" }],
  );

  // Cause 4: common Gulf/Egyptian refusals and location-at-work.
  for (const s of ["ماروم", "ما أروم اليوم", "ما يمديني", "مب فاضي", "ماقدر اليوم", "مش هينفع", "مش هعرف", "مش قادرة"]) {
    assertEquals(busyFromAskReply("done", s, todayCtx), [{ startMin: 0, endMin: 1440, reason: "rest" }], s);
  }
  assertEquals(
    busyFromAskReply("done", "هكون في الشغل لحد 5", todayCtx),
    [{ startMin: 0, endMin: 1020, reason: "quiet" }],
  );
  assertEquals(
    busyFromAskReply("done", "انا في الدوام لين ٥", todayCtx),
    [{ startMin: 0, endMin: 1020, reason: "quiet" }],
  );

  // Question gate applies to ANY refusal, not only bare لا.
  assertEquals(
    busyFromAskReply("done", "مش هقدر أدفع القسط", { question: "جبت اللبن؟", planDay: ASKED, askedDay: ASKED }),
    [],
  );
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

Deno.test("everyday replies table (causes 1-5 and positive replies)", () => {
  const Q_AVAIL = "تقدر تجيب الدوا النهارده؟";
  const Q_MILK = "جبت اللبن؟";
  const TODAY_CTX = { question: Q_AVAIL, planDay: ASKED, askedDay: ASKED };
  const TOMORROW_CTX = { question: Q_AVAIL, planDay: TOMORROW, askedDay: ASKED };
  const MILK_CTX = { question: Q_MILK, planDay: ASKED, askedDay: ASKED };
  const REST = [{ startMin: 0, endMin: 1440, reason: "rest" }];

  type Ctx = { question?: string | null; planDay?: string; askedDay?: string };
  type Expected = Array<{ startMin: number; endMin: number; reason: string }>;

  const CASES: ReadonlyArray<readonly [string, string, Ctx, Expected]> = [
    // Cause 1: negation before busy/commitment word
    ["مش مشغولة", "مش مشغولة", TODAY_CTX, []],
    ["مو مشغول اليوم", "مو مشغول اليوم", TODAY_CTX, []],
    ["مش صعب هجيبه", "مش صعب هجيبه", TODAY_CTX, []],
    ["مفيش عندي شغل", "مفيش عندي شغل", TODAY_CTX, []],
    ["ما عندي دوام اليوم", "ما عندي دوام اليوم", TODAY_CTX, []],
    // Cause 2: multi-thought replies
    ["مش هقدر النهارده ممكن بكرة (today)", "مش هقدر النهارده ممكن بكرة", TODAY_CTX, REST],
    ["مش هقدر النهارده ممكن بكرة (tomorrow)", "مش هقدر النهارده ممكن بكرة", TOMORROW_CTX, []],
    ["مقدرش النهارده، بكرة ينفع (today)", "مقدرش النهارده، بكرة ينفع", TODAY_CTX, REST],
    ["مقدرش النهارده، بكرة ينفع (tomorrow)", "مقدرش النهارده، بكرة ينفع", TOMORROW_CTX, []],
    ["عندي شغل بس هعدي عليه", "عندي شغل بس هعدي عليه", TODAY_CTX, []],
    ["صعب شوية بس هحاول", "صعب شوية بس هحاول", TODAY_CTX, []],
    ["مشغولة بس هخلص الساعة 4", "مشغولة بس هخلص الساعة 4", TODAY_CTX, [{ startMin: 0, endMin: 960, reason: "quiet" }]],
    ["مشغولة من الصبح لحد العصر", "مشغولة من الصبح لحد العصر", TODAY_CTX, [{ startMin: 480, endMin: 960, reason: "quiet" }]],
    // Cause 3: غير and إلا inversion
    ["مش فاضية غير بعد الساعة 5", "مش فاضية غير بعد الساعة 5", TODAY_CTX, [{ startMin: 0, endMin: 1020, reason: "quiet" }]],
    ["مش هقدر غير بعد ٦", "مش هقدر غير بعد ٦", TODAY_CTX, [{ startMin: 0, endMin: 1080, reason: "quiet" }]],
    ["ما اقدر الا بعد المغرب", "ما اقدر الا بعد المغرب", TODAY_CTX, [{ startMin: 0, endMin: 1080, reason: "quiet" }]],
    [
      "مش فاضية غير الساعة 5",
      "مش فاضية غير الساعة 5",
      TODAY_CTX,
      [{ startMin: 0, endMin: 1020, reason: "quiet" }, { startMin: 1080, endMin: 1440, reason: "quiet" }],
    ],
    // Cause 4: Gulf and common refusals
    ["ماروم", "ماروم", TODAY_CTX, REST],
    ["ما أروم اليوم", "ما أروم اليوم", TODAY_CTX, REST],
    ["ما يمديني", "ما يمديني", TODAY_CTX, REST],
    ["مب فاضي", "مب فاضي", TODAY_CTX, REST],
    ["ماقدر اليوم", "ماقدر اليوم", TODAY_CTX, REST],
    ["مش هينفع", "مش هينفع", TODAY_CTX, REST],
    ["مش هعرف", "مش هعرف", TODAY_CTX, REST],
    ["تعبانة والله مش قادرة", "تعبانة والله مش قادرة", TODAY_CTX, REST],
    ["هكون في الشغل لحد 5", "هكون في الشغل لحد 5", TODAY_CTX, [{ startMin: 0, endMin: 1020, reason: "quiet" }]],
    ["انا في الدوام لين ٥", "انا في الدوام لين ٥", TODAY_CTX, [{ startMin: 0, endMin: 1020, reason: "quiet" }]],
    // Cause 5: non-availability question
    ["مش هقدر أدفع القسط (milk)", "مش هقدر أدفع القسط", MILK_CTX, []],
    // Yes with timed engagement
    ["أيوه هروح بس عندي شغل لحد ٣", "أيوه هروح بس عندي شغل لحد ٣", TODAY_CTX, [{ startMin: 0, endMin: 900, reason: "quiet" }]],
    // Replies that must give nothing
    ["أيوه", "أيوه", TODAY_CTX, []],
    ["تمام", "تمام", TODAY_CTX, []],
    ["حاضر", "حاضر", TODAY_CTX, []],
    ["إن شاء الله", "إن شاء الله", TODAY_CTX, []],
    ["ماشي هجيبه وانا راجعة من الشغل", "ماشي هجيبه وانا راجعة من الشغل", TODAY_CTX, []],
    ["ممكن بعد ما أخلص دوام", "ممكن بعد ما أخلص دوام", TODAY_CTX, []],
    ["اجيبه بعد الدوام", "اجيبه بعد الدوام", TODAY_CTX, []],
    ["عندي وقت بعد الشغل", "عندي وقت بعد الشغل", TODAY_CTX, []],
    ["خلصت شغل وفاضية", "خلصت شغل وفاضية", TODAY_CTX, []],
    ["عندي عربية هوصلها", "عندي عربية هوصلها", TODAY_CTX, []],
    ["ماعنديش شغل بكرة (today)", "ماعنديش شغل بكرة", TODAY_CTX, []],
    ["ماعنديش شغل بكرة (tomorrow)", "ماعنديش شغل بكرة", TOMORROW_CTX, []],
  ];

  const failed: string[] = [];
  for (const [label, answer, ctx, expected] of CASES) {
    const got = busyFromAskReply("done", answer, ctx);
    if (JSON.stringify(got) !== JSON.stringify(expected)) {
      failed.push(`${label}: got ${JSON.stringify(got)} expected ${JSON.stringify(expected)}`);
    }
  }
  assertEquals(failed, [], `${failed.length}/${CASES.length} failed:\n${failed.join("\n")}`);
});
