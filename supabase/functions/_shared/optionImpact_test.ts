import { assertEquals } from "jsr:@std/assert@1";
import { optionImpact, type Option } from "./optionImpact.ts";

Deno.test("empty options returns empty array", () => {
  const result = optionImpact([], 100);
  assertEquals(result, []);
});

Deno.test("single affordable option is best", () => {
  const options: Option[] = [
    { id: "opt-1", label: "Option 1", cost: 50, minutesMoved: 30, peopleAffected: 1 },
  ];
  const result = optionImpact(options, 100);
  assertEquals(result, [
    {
      id: "opt-1",
      label: "Option 1",
      line: "٥٠ من الميزانية، تأجيل ٣٠ دقيقة",
      best: true,
    },
  ]);
});

Deno.test("unaffordable option is never best even with lower score", () => {
  const options: Option[] = [
    { id: "cheap-over", label: "Cheap Over Budget", cost: 150, minutesMoved: 0, peopleAffected: 0 },
    { id: "expensive-in", label: "Within Budget", cost: 100, minutesMoved: 10, peopleAffected: 1 },
  ];
  const result = optionImpact(options, 100);
  assertEquals(result[0].best, false);
  assertEquals(result[1].best, true);
});

Deno.test("none affordable results in no best option", () => {
  const options: Option[] = [
    { id: "opt-1", label: "Option 1", cost: 120, minutesMoved: 0, peopleAffected: 0 },
    { id: "opt-2", label: "Option 2", cost: 200, minutesMoved: 10, peopleAffected: 0 },
  ];
  const result = optionImpact(options, 100);
  assertEquals(result[0].best, false);
  assertEquals(result[1].best, false);
});

Deno.test("tie rules: score tie breaks by cost, then by id asc", () => {
  // opt-a: cost 20, mins 40, people 0 -> score = 20 + 20 = 40
  // opt-b: cost 10, mins 60, people 0 -> score = 10 + 30 = 40 (lower cost -> wins over a)
  const options1: Option[] = [
    { id: "opt-a", label: "A", cost: 20, minutesMoved: 40, peopleAffected: 0 },
    { id: "opt-b", label: "B", cost: 10, minutesMoved: 60, peopleAffected: 0 },
  ];
  const res1 = optionImpact(options1, 100);
  assertEquals(res1.find((r) => r.id === "opt-b")?.best, true);

  // Same score and same cost -> tie break by id asc
  const options2: Option[] = [
    { id: "z-opt", label: "Z", cost: 20, minutesMoved: 40, peopleAffected: 0 },
    { id: "a-opt", label: "A", cost: 20, minutesMoved: 40, peopleAffected: 0 },
  ];
  const res2 = optionImpact(options2, 100);
  assertEquals(res2.find((r) => r.id === "a-opt")?.best, true);
});

Deno.test("time part edges: 0, 59, 60, 90 -> '٢ ساعة'", () => {
  const options: Option[] = [
    { id: "t0", label: "Zero", cost: 0, minutesMoved: 0, peopleAffected: 0 },
    { id: "t59", label: "59m", cost: 0, minutesMoved: 59, peopleAffected: 0 },
    { id: "t60", label: "60m", cost: 0, minutesMoved: 60, peopleAffected: 0 },
    { id: "t90", label: "90m", cost: 0, minutesMoved: 90, peopleAffected: 0 },
  ];
  const result = optionImpact(options, 50);

  assertEquals(result[0].line, "من غير تكلفة، الجدول زي ما هو");
  assertEquals(result[1].line, "من غير تكلفة، تأجيل ٥٩ دقيقة");
  assertEquals(result[2].line, "من غير تكلفة، تأجيل ١ ساعة");
  assertEquals(result[3].line, "من غير تكلفة، تأجيل ٢ ساعة");
});

Deno.test("over-budget note appended when cost > budgetLeft", () => {
  const options: Option[] = [
    { id: "over", label: "Over", cost: 150, minutesMoved: 0, peopleAffected: 0 },
  ];
  const result = optionImpact(options, 100);
  assertEquals(result[0].line, "١٥٠ من الميزانية (أكتر من المتبقي)، الجدول زي ما هو");
});

Deno.test("Arabic-Indic digits conversion for all digits 0-9", () => {
  const options: Option[] = [
    { id: "digits", label: "Digits", cost: 12345, minutesMoved: 67890, peopleAffected: 0 },
  ];
  const result = optionImpact(options, 20000);
  assertEquals(result[0].line, "١٢٣٤٥ من الميزانية، تأجيل ١١٣٢ ساعة");
});
