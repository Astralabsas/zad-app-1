import { assertEquals } from "jsr:@std/assert@1";
import { Chore, familyMeeting } from "./familyMeeting.ts";

Deno.test("empty chores list returns peaceful headline and empty arrays", () => {
  const result = familyMeeting([], "2025-02-28");
  assertEquals(result, {
    done: [],
    late: [],
    nextWeek: [],
    headline: "أسبوع هادئ، لا مهام.",
  });
});

Deno.test("grouping done by owner with null -> 'البيت'", () => {
  const chores: Chore[] = [
    { title: "تنظيف الصالة", owner: null, due: "2025-02-27", doneAt: "2025-02-27T10:00:00Z" },
    { title: "رمي الزبالة", owner: null, due: "2025-02-28", doneAt: "2025-02-28" },
    { title: "طبخ الغدا", owner: "أحمد", due: "2025-02-26", doneAt: "2025-02-26" },
  ];

  const result = familyMeeting(chores, "2025-02-28");

  assertEquals(result.done, [
    { owner: "البيت", count: 2 },
    { owner: "أحمد", count: 1 },
  ]);
});

Deno.test("late sorted and capped at 5 while headline counts all", () => {
  const chores: Chore[] = [
    { title: "مهمة 7", owner: "علي", due: "2025-02-25", doneAt: null },
    { title: "مهمة 1", owner: "أحمد", due: "2025-02-20", doneAt: null },
    { title: "مهمة 3", owner: "سارة", due: "2025-02-22", doneAt: null },
    { title: "مهمة 2", owner: "مريم", due: "2025-02-21", doneAt: null },
    { title: "مهمة 5", owner: null, due: "2025-02-24", doneAt: null },
    { title: "مهمة 4", owner: "زياد", due: "2025-02-23", doneAt: null },
    { title: "مهمة 6", owner: "خالد", due: "2025-02-26", doneAt: null },
  ];

  const result = familyMeeting(chores, "2025-02-27");

  assertEquals(result.late.length, 5);
  assertEquals(result.late, [
    { title: "مهمة 1", owner: "أحمد" },
    { title: "مهمة 2", owner: "مريم" },
    { title: "مهمة 3", owner: "سارة" },
    { title: "مهمة 4", owner: "زياد" },
    { title: "مهمة 5", owner: "البيت" },
  ]);
  assertEquals(result.headline, "أُنجز ٠ من المهام، و٧ متأخرة.");
});

Deno.test("nextWeek window edges (today and today+7 included, today+8 excluded)", () => {
  const today = "2025-02-28";
  const chores: Chore[] = [
    { title: "مهمة اليوم", owner: "أحمد", due: "2025-02-28", doneAt: null },
    { title: "مهمة بعد 7 أيام", owner: "أحمد", due: "2025-03-07", doneAt: null },
    { title: "مهمة بعد 8 أيام", owner: "أحمد", due: "2025-03-08", doneAt: null },
    { title: "مهمة سارة", owner: "سارة", due: "2025-03-02", doneAt: null },
  ];

  const result = familyMeeting(chores, today);

  assertEquals(result.nextWeek, [
    { owner: "أحمد", titles: ["مهمة اليوم", "مهمة بعد 7 أيام"] },
    { owner: "سارة", titles: ["مهمة سارة"] },
  ]);
});

Deno.test("done outside the week ignored", () => {
  const today = "2025-02-28"; // weekStart = 2025-02-22
  const chores: Chore[] = [
    { title: "قبل الأسبوع بـ يوم", owner: "أحمد", due: "2025-02-20", doneAt: "2025-02-21" },
    { title: "في بداية الأسبوع", owner: "أحمد", due: "2025-02-22", doneAt: "2025-02-22" },
    { title: "اليوم", owner: "أحمد", due: "2025-02-28", doneAt: "2025-02-28T23:59:59Z" },
  ];

  const result = familyMeeting(chores, today);

  assertEquals(result.done, [{ owner: "أحمد", count: 2 }]);
  assertEquals(result.headline, "أُنجز ٢ من المهام.");
});

Deno.test("Arabic-Indic digits in headline", () => {
  const today = "2025-02-28";
  const chores: Chore[] = [];

  // Add 12 done chores
  for (let i = 0; i < 12; i++) {
    chores.push({ title: `تم ${i}`, owner: "أحمد", due: today, doneAt: today });
  }
  // Add 3 late chores
  for (let i = 0; i < 3; i++) {
    chores.push({ title: `متأخر ${i}`, owner: "سارة", due: "2025-02-20", doneAt: null });
  }

  const result = familyMeeting(chores, today);

  assertEquals(result.headline, "أُنجز ١٢ من المهام، و٣ متأخرة.");
});

Deno.test("sort order ties by owner in done list", () => {
  const today = "2025-02-28";
  const chores: Chore[] = [
    { title: "1", owner: "سارة", due: today, doneAt: today },
    { title: "2", owner: "سارة", due: today, doneAt: today },
    { title: "3", owner: "أحمد", due: today, doneAt: today },
    { title: "4", owner: "أحمد", due: today, doneAt: today },
    { title: "5", owner: "باسم", due: today, doneAt: today },
    { title: "6", owner: "باسم", due: today, doneAt: today },
  ];

  const result = familyMeeting(chores, today);

  assertEquals(result.done, [
    { owner: "أحمد", count: 2 },
    { owner: "باسم", count: 2 },
    { owner: "سارة", count: 2 },
  ]);
});
