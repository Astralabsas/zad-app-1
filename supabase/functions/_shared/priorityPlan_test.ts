import { assertEquals } from "jsr:@std/assert@1";
import { priorityPlan, FamilyEvent } from "./priorityPlan.ts";

Deno.test("1. no events", () => {
  const result = priorityPlan([]);
  assertEquals(result, {
    clashes: [],
    keep: [],
    move: [],
    summary: "لا يوجد تعارض.",
  });
});

Deno.test("2. no overlap (touching end==start is not overlap)", () => {
  const events: FamilyEvent[] = [
    {
      id: "evt1",
      title: "Event 1",
      person: "Ali",
      kind: "school",
      start: "2025-05-10T09:00:00Z",
      end: "2025-05-10T10:00:00Z",
      movable: true,
    },
    {
      id: "evt2",
      title: "Event 2",
      person: "Ali",
      kind: "food",
      start: "2025-05-10T10:00:00Z",
      end: "2025-05-10T11:00:00Z",
      movable: true,
    },
  ];

  const result = priorityPlan(events);
  assertEquals(result, {
    clashes: [],
    keep: ["evt1", "evt2"],
    move: [],
    summary: "لا يوجد تعارض.",
  });
});

Deno.test("3. same person overlap, medicine beats school", () => {
  const events: FamilyEvent[] = [
    {
      id: "sch1",
      title: "المدرسة",
      person: "Ali",
      kind: "school",
      start: "2025-05-10T09:00:00Z",
      end: "2025-05-10T11:00:00Z",
      movable: true,
    },
    {
      id: "med1",
      title: "جرعة الدواء",
      person: "Ali",
      kind: "medicine",
      start: "2025-05-10T10:00:00Z",
      end: "2025-05-10T12:00:00Z",
      movable: true,
    },
  ];

  const result = priorityPlan(events);
  assertEquals(result, {
    clashes: [["med1", "sch1"]],
    keep: ["med1"],
    move: [{ id: "sch1", reason: "جرعة الدواء أهم" }],
    summary: "١ تعارض، سنؤجل ١.",
  });
});

Deno.test("4. different persons overlap but both movable is not a clash", () => {
  const events: FamilyEvent[] = [
    {
      id: "evt1",
      title: "Ali Event",
      person: "Ali",
      kind: "school",
      start: "2025-05-10T09:00:00Z",
      end: "2025-05-10T11:00:00Z",
      movable: true,
    },
    {
      id: "evt2",
      title: "Sara Event",
      person: "Sara",
      kind: "medicine",
      start: "2025-05-10T10:00:00Z",
      end: "2025-05-10T12:00:00Z",
      movable: true,
    },
  ];

  const result = priorityPlan(events);
  assertEquals(result, {
    clashes: [],
    keep: ["evt1", "evt2"],
    move: [],
    summary: "لا يوجد تعارض.",
  });
});

Deno.test("5. both not movable is a clash with nothing moved", () => {
  const events: FamilyEvent[] = [
    {
      id: "evt1",
      title: "صيانة البيت",
      person: "Ali",
      kind: "home",
      start: "2025-05-10T09:00:00Z",
      end: "2025-05-10T11:00:00Z",
      movable: false,
    },
    {
      id: "evt2",
      title: "الغداء العائلي",
      person: "Sara",
      kind: "food",
      start: "2025-05-10T10:00:00Z",
      end: "2025-05-10T12:00:00Z",
      movable: false,
    },
  ];

  const result = priorityPlan(events);
  assertEquals(result, {
    clashes: [["evt1", "evt2"]],
    keep: ["evt1", "evt2"],
    move: [],
    summary: "١ تعارض، ومحتاج قرارك.",
  });
});

Deno.test("6. loser not movable makes winner move with the right reason", () => {
  const events: FamilyEvent[] = [
    {
      id: "sch1",
      title: "امتحان النهائي",
      person: "Ali",
      kind: "school",
      start: "2025-05-10T09:00:00Z",
      end: "2025-05-10T11:00:00Z",
      movable: false,
    },
    {
      id: "med1",
      title: "جرعة الدواء",
      person: "Ali",
      kind: "medicine",
      start: "2025-05-10T10:00:00Z",
      end: "2025-05-10T12:00:00Z",
      movable: true,
    },
  ];

  const result = priorityPlan(events);
  assertEquals(result, {
    clashes: [["med1", "sch1"]],
    keep: ["sch1"],
    move: [{ id: "med1", reason: "امتحان النهائي لا يتأجل" }],
    summary: "١ تعارض، سنؤجل ١.",
  });
});

Deno.test("7. three-way clash where a moved event stops clashing", () => {
  const events: FamilyEvent[] = [
    {
      id: "e1",
      title: "دواء الصباح",
      person: "Ali",
      kind: "medicine",
      start: "2025-05-10T09:00:00Z",
      end: "2025-05-10T10:30:00Z",
      movable: true,
    },
    {
      id: "e2",
      title: "فحص طبي",
      person: "Ali",
      kind: "health",
      start: "2025-05-10T10:00:00Z",
      end: "2025-05-10T11:30:00Z",
      movable: true,
    },
    {
      id: "e3",
      title: "غداء",
      person: "Ali",
      kind: "food",
      start: "2025-05-10T11:00:00Z",
      end: "2025-05-10T12:30:00Z",
      movable: true,
    },
  ];

  // e1 overlaps e2 (10:00-10:30)
  // e2 overlaps e3 (11:00-11:30)
  // e1 and e3 do NOT overlap (09:00-10:30 vs 11:00-12:30)
  // Clash 1: (e1, e2) -> e1 (medicine, rank 0) wins, e2 moves.
  // When e2 is moved, clash (e2, e3) is skipped because e2 is already moved.
  // Thus e3 is preserved in keep!

  const result = priorityPlan(events);
  assertEquals(result, {
    clashes: [
      ["e1", "e2"],
      ["e2", "e3"],
    ],
    keep: ["e1", "e3"],
    move: [{ id: "e2", reason: "دواء الصباح أهم" }],
    summary: "٢ تعارض، سنؤجل ١.",
  });
});

Deno.test("8. Arabic-Indic digits formatting for multiple clashes and moved items", () => {
  // Create 10 overlapping events for same person where 1 stays and 9 move
  const events: FamilyEvent[] = [
    {
      id: "med1",
      title: "دواء رئيسي",
      person: "Ali",
      kind: "medicine",
      start: "2025-05-10T10:00:00Z",
      end: "2025-05-10T12:00:00Z",
      movable: true,
    },
  ];

  for (let i = 1; i <= 9; i++) {
    events.push({
      id: `other${i}`,
      title: `حدث ${i}`,
      person: "Ali",
      kind: "other",
      start: "2025-05-10T10:30:00Z",
      end: "2025-05-10T11:30:00Z",
      movable: true,
    });
  }

  const result = priorityPlan(events);
  // Total pair clashes: med1 with 9 events (9) + pairs between other events
  // med1 moves all other events first because med1 has rank 0.
  // C > 0, M = 9 -> Arabic-Indic digits should be used.
  assertEquals(result.move.length, 9);
  assertEquals(result.summary.includes("٩"), true);
});
