import { assertEquals } from "jsr:@std/assert@1";
import { Chore, familyMeeting } from "./familyMeeting.ts";

Deno.test("empty chores array returns idle headline and empty sections", () => {
  const card = familyMeeting([], "2025-05-10");
  assertEquals(card, {
    done: [],
    late: [],
    nextWeek: [],
    headline: "أسبوع هادي، مفيش مهام.",
  });
});

Deno.test("grouping done by owner with null -> البيت", () => {
  const chores: Chore[] = [
    { title: "Task 1", owner: null, due: null, doneAt: "2025-05-10T10:00:00Z" },
    { title: "Task 2", owner: null, due: null, doneAt: "2025-05-08" },
    { title: "Task 3", owner: "أحمد", due: null, doneAt: "2025-05-09" },
  ];
  const card = familyMeeting(chores, "2025-05-10");
  assertEquals(card.done, [
    { owner: "البيت", count: 2 },
    { owner: "أحمد", count: 1 },
  ]);
});

Deno.test("late sorted and capped at 5 while headline counts all late chores", () => {
  const chores: Chore[] = [
    { title: "L7", owner: "علي", due: "2025-05-07", doneAt: null },
    { title: "L1", owner: "أحمد", due: "2025-05-01", doneAt: null },
    { title: "L4", owner: "سارة", due: "2025-05-04", doneAt: null },
    { title: "L2", owner: null, due: "2025-05-02", doneAt: null },
    { title: "L5", owner: "علي", due: "2025-05-05", doneAt: null },
    { title: "L3", owner: "سارة", due: "2025-05-03", doneAt: null },
    { title: "L6", owner: "أحمد", due: "2025-05-06", doneAt: null },
  ];
  const card = familyMeeting(chores, "2025-05-10");

  assertEquals(card.late.length, 5);
  assertEquals(card.late, [
    { title: "L1", owner: "أحمد" },
    { title: "L2", owner: "البيت" },
    { title: "L3", owner: "سارة" },
    { title: "L4", owner: "سارة" },
    { title: "L5", owner: "علي" },
  ]);
  assertEquals(card.headline, "اتعمل ٠ حاجة، و٧ متأخرة.");
});

Deno.test("nextWeek window edges (today and today+7 included, today+8 excluded)", () => {
  const today = "2025-05-10";
  const chores: Chore[] = [
    { title: "Edge Today", owner: "أحمد", due: "2025-05-10", doneAt: null },
    { title: "Edge Plus 7", owner: "أحمد", due: "2025-05-17", doneAt: null },
    { title: "Edge Plus 8", owner: "أحمد", due: "2025-05-18", doneAt: null },
  ];
  const card = familyMeeting(chores, today);

  assertEquals(card.nextWeek, [
    {
      owner: "أحمد",
      titles: ["Edge Today", "Edge Plus 7"],
    },
  ]);
});

Deno.test("done outside the week ignored", () => {
  const today = "2025-05-10"; // weekStart = 2025-05-04
  const chores: Chore[] = [
    { title: "Too old", owner: "أحمد", due: null, doneAt: "2025-05-03" },
    { title: "Start edge", owner: "أحمد", due: null, doneAt: "2025-05-04" },
    { title: "Today edge", owner: "سارة", due: null, doneAt: "2025-05-10" },
    { title: "Future done", owner: "علي", due: null, doneAt: "2025-05-11" },
  ];
  const card = familyMeeting(chores, today);

  assertEquals(card.done, [
    { owner: "أحمد", count: 1 },
    { owner: "سارة", count: 1 },
  ]);
});

Deno.test("Arabic-Indic digits in headline", () => {
  const chores: Chore[] = [];
  for (let i = 0; i < 12; i++) {
    chores.push({ title: `Done ${i}`, owner: "أحمد", due: null, doneAt: "2025-05-10" });
  }
  for (let i = 0; i < 6; i++) {
    chores.push({ title: `Late ${i}`, owner: "سارة", due: `2025-05-0${i + 1}`, doneAt: null });
  }
  const card = familyMeeting(chores, "2025-05-10");
  assertEquals(card.headline, "اتعمل ١٢ حاجة، و٦ متأخرة.");
});

Deno.test("sort order ties by owner", () => {
  const chores: Chore[] = [
    { title: "T1", owner: "سارة", due: null, doneAt: "2025-05-10" },
    { title: "T2", owner: "أحمد", due: null, doneAt: "2025-05-10" },
    { title: "T3", owner: "علي", due: null, doneAt: "2025-05-10" },
    { title: "T4", owner: "علي", due: null, doneAt: "2025-05-10" },
  ];
  const card = familyMeeting(chores, "2025-05-10");

  assertEquals(card.done, [
    { owner: "علي", count: 2 },
    { owner: "أحمد", count: 1 },
    { owner: "سارة", count: 1 },
  ]);
});
