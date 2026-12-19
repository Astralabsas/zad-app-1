import { assertEquals } from "jsr:@std/assert@1";
import { clock, familyDayText } from "./familyDayText.ts";

Deno.test("clock values", () => {
  assertEquals(clock(0), "12:00 ص");
  assertEquals(clock(545), "9:05 ص");
  assertEquals(clock(720), "12:00 م");
  assertEquals(clock(1020), "5:00 م");
});

Deno.test("count 0", () => {
  const out = familyDayText([], [], 0);
  assertEquals(out, "مفيش مواعيد ولا مشاوير مسجّلة في اليوم ده.");
});

Deno.test("no collisions", () => {
  const out = familyDayText([], [], 3);
  assertEquals(out, "مفيش تعارض في اليوم ده (3 مواعيد ومشاوير).");
});

Deno.test("one shift with a driver plus one defer, given out of order", () => {
  const collisions = [
    { kind: "overlap", detailAr: "تعارض بين المواعيد" },
  ];
  const plan = [
    {
      taskTitle: "مدرسة",
      action: "defer" as const,
      assignedStartMin: 600,
      driverName: null,
    },
    {
      taskTitle: "عمل",
      action: "shift" as const,
      assignedStartMin: 540,
      driverName: "أحمد",
    },
  ];
  const out = familyDayText(collisions, plan, 2);
  const expected = [
    "فيه تعارض في اليوم ده:",
    "- تعارض بين المواعيد",
    "اقتراح زاد:",
    "- «عمل» يتنقل لـ9:00 ص مع أحمد",
    "- «مدرسة» يتأجل ليوم تاني",
    "ده اقتراح بس: اسأل العميل الأول، ومتغيّرش أي ميعاد من غير موافقته.",
  ].join("\n");
  assertEquals(out, expected);
});

Deno.test("all keep with a collision", () => {
  const collisions = [
    { kind: "overlap", detailAr: "تعارض" },
  ];
  const plan = [
    {
      taskTitle: "عمل",
      action: "keep" as const,
      assignedStartMin: 540,
      driverName: null,
    },
  ];
  const out = familyDayText(collisions, plan, 1);
  const expected = [
    "فيه تعارض في اليوم ده:",
    "- تعارض",
    "مالقيتش ترتيب أحسن. اسأل العميل يحب يغيّر أنهي واحد.",
  ].join("\n");
  assertEquals(out, expected);
});

Deno.test("5 collisions show only 4", () => {
  const collisions = [
    { kind: "a", detailAr: "واحد" },
    { kind: "b", detailAr: "اثنين" },
    { kind: "c", detailAr: "تلاتة" },
    { kind: "d", detailAr: "أربعة" },
    { kind: "e", detailAr: "خمسة" },
  ];
  const plan = [
    {
      taskTitle: "عمل",
      action: "keep" as const,
      assignedStartMin: 540,
      driverName: null,
    },
  ];
  const out = familyDayText(collisions, plan, 5);
  const expected = [
    "فيه تعارض في اليوم ده:",
    "- واحد",
    "- اثنين",
    "- تلاتة",
    "- أربعة",
    "مالقيتش ترتيب أحسن. اسأل العميل يحب يغيّر أنهي واحد.",
  ].join("\n");
  assertEquals(out, expected);
});
