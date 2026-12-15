import { assertEquals } from "jsr:@std/assert@1";
import { doubtAsk, type Oddity } from "./doubtAsk.ts";

Deno.test("doubtAsk: empty odds returns null", () => {
  const result = doubtAsk([], []);
  assertEquals(result, null);
});

Deno.test("doubtAsk: asked key is skipped", () => {
  const odds: Oddity[] = [
    { key: "groceries", kind: "money", label: "طلبات البيت", expected: 100, actual: 200 },
  ];
  const result = doubtAsk(odds, ["groceries"]);
  assertEquals(result, null);
});

Deno.test("doubtAsk: expected <= 0 is skipped", () => {
  const odds: Oddity[] = [
    { key: "item0", kind: "stock", label: "شاش", expected: 0, actual: 5 },
    { key: "itemNeg", kind: "money", label: "سلفة", expected: -10, actual: 20 },
  ];
  const result = doubtAsk(odds, []);
  assertEquals(result, null);
});

Deno.test("doubtAsk: empty trimmed label is skipped", () => {
  const odds: Oddity[] = [
    { key: "blank", kind: "stock", label: "   ", expected: 10, actual: 20 },
  ];
  const result = doubtAsk(odds, []);
  assertEquals(result, null);
});

Deno.test("doubtAsk: gap below 0.3 returns null", () => {
  const odds: Oddity[] = [
    { key: "bill", kind: "money", label: "الكهرباء", expected: 100, actual: 120 },
  ];
  const result = doubtAsk(odds, []);
  assertEquals(result, null);
});

Deno.test("doubtAsk: largest gap wins", () => {
  const odds: Oddity[] = [
    { key: "stock_med", kind: "stock", label: "بانادول", expected: 10, actual: 4 }, // gap = 0.6
    { key: "bill", kind: "money", label: "بنزين", expected: 100, actual: 200 }, // gap = 1.0
  ];
  const result = doubtAsk(odds, []);
  assertEquals(result?.key, "bill");
});

Deno.test("doubtAsk: tie by key asc", () => {
  const odds: Oddity[] = [
    { key: "z_key", kind: "stock", label: "أنسولين", expected: 100, actual: 150 }, // gap = 0.5
    { key: "a_key", kind: "stock", label: "شرائط", expected: 100, actual: 150 }, // gap = 0.5
  ];
  const result = doubtAsk(odds, []);
  assertEquals(result?.key, "a_key");
});

Deno.test("doubtAsk: question text and options for money kind", () => {
  const odds: Oddity[] = [
    { key: "k1", kind: "money", label: "خضار", expected: 50, actual: 100 },
  ];
  const result = doubtAsk(odds, []);
  assertEquals(result, {
    key: "k1",
    question: "«خضار» صرفها 100 بدل حوالي 50. حصل حاجة؟",
    options: ["أيوه، مصروف مرة واحدة", "لأ، غلط في التسجيل", "متسألنيش تاني"],
  });
});

Deno.test("doubtAsk: question text and options for stock kind", () => {
  const odds: Oddity[] = [
    { key: "k2", kind: "stock", label: "قطن", expected: 10, actual: 2 },
  ];
  const result = doubtAsk(odds, []);
  assertEquals(result, {
    key: "k2",
    question: "«قطن» خلص أسرع من المعتاد. حد بيستعمله أكتر؟",
    options: ["أيوه", "لأ، اتكب أو باظ", "متسألنيش تاني"],
  });
});

Deno.test("doubtAsk: question text and options for dose kind", () => {
  const odds: Oddity[] = [
    { key: "k3", kind: "dose", label: "فيتامين د", expected: 1, actual: 2 },
  ];
  const result = doubtAsk(odds, []);
  assertEquals(result, {
    key: "k3",
    question: "جرعة «فيتامين د» مش ماشية زي الجدول. نغيّر المعاد؟",
    options: ["أيوه نغيّره", "لأ، نسيت بس", "متسألنيش تاني"],
  });
});

Deno.test("doubtAsk: question text and options for schedule kind", () => {
  const odds: Oddity[] = [
    { key: "k4", kind: "schedule", label: "تمرين المشي", expected: 3, actual: 1 },
  ];
  const result = doubtAsk(odds, []);
  assertEquals(result, {
    key: "k4",
    question: "«تمرين المشي» بيتأجل كتير. نشوف له وقت أنسب؟",
    options: ["أيوه", "لأ", "متسألنيش تاني"],
  });
});

Deno.test("doubtAsk: numbers are rounded to integers", () => {
  const odds: Oddity[] = [
    { key: "k_round", kind: "money", label: "فواتير", expected: 49.6, actual: 102.4 },
  ];
  const result = doubtAsk(odds, []);
  assertEquals(result?.question, "«فواتير» صرفها 102 بدل حوالي 50. حصل حاجة؟");
});
