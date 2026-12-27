import { assertEquals } from "jsr:@std/assert@1";
import { doubtAsk, type Oddity, type Ask } from "./doubtAsk.ts";

function run(odds: Oddity[], asked: string[] = []): Ask {
  return doubtAsk(odds, asked);
}

// 1. empty list returns null
assertEquals(run([]), null);

// 2. skip oddities whose key is already asked
assertEquals(
  run(
    [
      { key: "a", kind: "money", label: "قرض", expected: 100, actual: 200 },
    ],
    ["a"],
  ),
  null,
);

// 3. skip when label is empty after trim
assertEquals(
  run([
    { key: "b", kind: "stock", label: "   ", expected: 10, actual: 20 },
  ]),
  null,
);

// 4. skip when expected <= 0
assertEquals(
  run([
    { key: "c", kind: "dose", label: "دواء", expected: 0, actual: 5 },
  ]),
  null,
);

// 5. gap below 0.3 returns null
assertEquals(
  run([
    { key: "d", kind: "schedule", label: "موعد", expected: 100, actual: 120 },
  ]),
  null,
);

// 6. largest gap wins, tie by key asc
const oddsTie: Oddity[] = [
  { key: "z", kind: "money", label: "مصاريف", expected: 100, actual: 200 }, // gap 1.0
  { key: "a", kind: "money", label: "قرض", expected: 100, actual: 200 }, // same gap, key a < z
];
const resultTie = run(oddsTie);
assertEquals(resultTie?.key, "a");

// 7. each kind produces correct text and options (money)
const moneyOdd: Oddity = {
  key: "m1",
  kind: "money",
  label: "قرض",
  expected: 150.4,
  actual: 250.6,
};
const moneyAsk = run([moneyOdd]) as Ask;
if (!moneyAsk) throw new Error("expected ask");
assertEquals(
  moneyAsk.question,
  "«قرض» صرفها 251 بدل حوالي 150. حصل حاجة؟",
);
assertEquals(moneyAsk.options, [
  "أيوه، مصروف مرة واحدة",
  "لأ، غلط في التسجيل",
  "متسألنيش تاني",
]);

// stock
const stockOdd: Oddity = {
  key: "s1",
  kind: "stock",
  label: "مخزون",
  expected: 10,
  actual: 5,
};
const stockAsk = run([stockOdd]) as Ask;
if (!stockAsk) throw new Error("expected ask");
assertEquals(
  stockAsk.question,
  "«مخزون» خلص أسرع من المعتاد. حد بيستعمله أكتر؟",
);
assertEquals(stockAsk.options, [
  "أيوه",
  "لأ، اتكب أو باظ",
  "متسألنيش تاني",
]);

// dose
const doseOdd: Oddity = {
  key: "d1",
  kind: "dose",
  label: "إنسولين",
  expected: 30,
  actual: 10,
};
const doseAsk = run([doseOdd]) as Ask;
if (!doseAsk) throw new Error("expected ask");
assertEquals(
  doseAsk.question,
  "جرعة «إنسولين» مش ماشية زي الجدول. نغيّر المعاد؟",
);
assertEquals(doseAsk.options, [
  "أيوه نغيّره",
  "لأ، نسيت بس",
  "متسألنيش تاني",
]);

// schedule
const schedOdd: Oddity = {
  key: "s2",
  kind: "schedule",
  label: "موعد فحص",
  expected: 20,
  actual: 5,
};
const schedAsk = run([schedOdd]) as Ask;
if (!schedAsk) throw new Error("expected ask");
assertEquals(
  schedAsk.question,
  "«موعد فحص» بيتأجل كتير. نشوف له وقت أنسب؟",
);
assertEquals(schedAsk.options, ["أيوه", "لأ", "متسألنيش تاني"]);
