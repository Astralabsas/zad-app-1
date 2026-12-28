import { assert, assertEquals } from "jsr:@std/assert";
import { type BudgetPlan, describeBudgetPlan } from "../zad-brain/restockBudget.ts";
import { answerAsk, type AskFacts } from "../zad-brain/systemAnswers.ts";
import { GUARD_REPLIES } from "../zad-brain/guardReplies.ts";
import * as money from "../zad-brain/moneySafety.ts";
import * as claims from "../zad-brain/specialists.ts";
import { inDialect } from "./gulfWording.ts";
import { CONFLICT_REPLY } from "./rememberOutcome.ts";

/** Words and shapes that only an Egyptian sentence has. */
const EGYPTIAN =
  /(?<![\p{L}\p{M}])[وفبل]?(?:مش|مفيش|ده|دي|دول|كده|دلوقتي|النهارده|امبارح|لسه|لأ|أيوه|إيه|ايه|كام|ليه|فين|إزاي|ازاي|امتى|إمتى|عايز\p{L}*|عاوز\p{L}*|معاك|معايا|زي|كتير|أكتر|تاني|تانية|حاجة|حاجات|بقى|بقت|فاتت|خد|بيك|ليك|قايمة|القايمة|ميعاد\p{L}*|مستني\p{L}*|الدهب|المرتب|القبض|أنهي|بتاع\p{L}*|م\p{L}{2,}ش|مت(?:سجل|حدد)\p{L}*|ه[تينأ]\p{L}{2,}|ب[تين]\p{L}{3,})(?![\p{L}\p{M}])/gu;

const left = (text: string) => [...inDialect(text, "SA").matchAll(EGYPTIAN)].map((m) => m[0]);

/** Every Arabic sentence written in a piece of source, without the comments. */
const sentences = (source: string) =>
  [...source.split("\n").filter((l) => !/^\s*(\/\/|\*|\/\*)/.test(l)).join("\n").matchAll(/"((?:[^"\\\n]|\\.)*)"|`((?:[^`\\]|\\.)*)`/g)]
    .map((m) => (m[1] ?? m[2]).replaceAll("\\n", "\n").replaceAll('"', " ")).filter((s) => /[ء-ي]/.test(s));

const read = (file: string) => Deno.readTextFile(new URL(`../zad-brain/${file}`, import.meta.url));
const piece = (source: string, from: string, to = "\n}\n") => {
  const start = source.indexOf(from);
  assert(start >= 0, `«${from}» is gone: point this test at the new place`);
  return source.slice(start, source.indexOf(to, start));
};

Deno.test("no Egyptian word is left in what the rules say to a Gulf customer", async () => {
  const [answers, cards, staff, index, kin, family, familyTurn, matter, plan, report] = await Promise.all(
    ["systemAnswers.ts", "dailyCards.ts", "staff.ts", "index.ts", "kinAsk.ts", "familyQuestion.ts", "familyQuestionTurn.ts", "homeMatter.ts", "openPlan.ts", "familyReport.ts", "dayChange.ts"].map(read),
  );
  const said = {
    answers: sentences(piece(answers, "export function leftAfter") + piece(answers, "export function answerAsk", "function restockAnswer")),
    cards: sentences(cards),
    staff: [
      ...staff.split("staffCard(").slice(1).flatMap((call) => sentences(call.slice(0, call.search(/\)(?:,\n|;\n|, daysLeft)/)))),
      ...sentences(piece(staff, "export function medicineCards") + piece(staff, "export function documentCard")),
    ],
    kin: sentences(piece(kin, "function question") + piece(kin, "async function carryOut")),
    family: sentences(piece(familyTurn, "const SAY = {", "\n};\n") + piece(family, "export function repliesText") + piece(family, "export function whoText") + piece(family, "export const offerToAsk", "\n")),
    report: sentences(piece(report, "const SAY = {", "\n};\n")),
    plan: sentences(
      piece(plan, "export async function loadPlan", "// ── what is said") + piece(plan, "export function planText", "/** For both prompts") + piece(plan, "export function buySteps"),
    ),
    // The lines for the model stay Egyptian.
    matter: sentences(
      (piece(matter, "const WORDS", "const localDay") + matter.slice(matter.indexOf("export const openNote")))
        .split("\n").filter((l) => !/plain|test\(|_ASKED|^ *(?:block|\?|: ") |لو رسالته|السيستم|الموضوع اتقفل|===|YES|NO =|COST|طالب|\(\?:/.test(l)).join("\n"),
    ),
    quick: sentences(piece(index, "async function answerFastPath").split("\n").filter((l) => /reply|day =/.test(l)).join("\n")),
  };
  // A move of the code must not leave this test reading nothing.
  assert(said.answers.length > 90 && said.cards.length > 15 && said.staff.length > 45 && said.quick.length > 8 && said.matter.length > 25,
    JSON.stringify(Object.entries(said).map(([k, v]) => [k, v.length])));
  const missing = Object.values(said).flat().flatMap((s) => left(s).map((word) => `${word}  ←  ${s}`));
  assertEquals(missing, [], "add the word to WORDS in gulfWording.ts");
});

Deno.test("the shopping plan answer has no Egyptian word left either", () => {
  const plan: BudgetPlan = {
    budget: 300, spent: 100, left: 200, needPrice: [{ name: "مسكّن", tier: "essential" }, { name: "شاي", tier: "important" }],
    buy: [{ name: "رز", price: 60, tier: "essential", source: "paid" }, { name: "جبنة", price: 40, tier: "important", source: "list" }],
    essentialsShort: [{ name: "زيت", price: 500 }], skipped: [{ name: "عصير", price: 30, tier: "luxury" }],
    medicines: [{ name: "مسكّن", daysLeft: 2, price: null, priceSource: null }, { name: "فيتامين", daysLeft: 0, price: null, priceSource: null }],
  };
  const empty = { ...plan, buy: [], medicines: [] };
  for (const p of [plan, empty]) {
    const reply = answerAsk({ kind: "restock", budget: 300 }, { snap: {}, restock: describeBudgetPlan(p, "ريال", ["لاكتوز"]) } as unknown as AskFacts);
    assert(reply, "the plan did not become an answer");
    assertEquals(left(reply), [], inDialect(reply, "SA"));
    assert(!reply.includes("تتقال"), "a line meant for the model reached the customer");
  }
});

Deno.test("whole sentences read right, and Egyptian stays as written", () => {
  const pairs = [
    ["المتاح معاك 500 ريال.\nفاضل 10 أيام على آخر الدورة، يعني حوالي 50 ريال في اليوم.",
      "المتاح معك 500 ريال.\nباقي 10 أيام على آخر الدورة، يعني حوالي 50 ريال في اليوم."],
    ["لا، على الوتيرة دي (90 ريال في اليوم) مش هتكفي لحد المرتب.", "لا، على هالوتيرة (90 ريال في اليوم) ما راح تكفي إلى الراتب."],
    ["مفيش مصاريف متسجلة النهارده.", "ما فيه مصاريف مسجلة اليوم."],
    ["بعت كود الدعوة لحد منهم، ولسه محدش من البيت انضم.", "بعت كود الدعوة لأحد منهم، وللحين ما انضم أحد من البيت."],
  ];
  for (const [egyptian, gulf] of pairs) {
    assertEquals(inDialect(egyptian, "SA"), gulf);
    assertEquals(inDialect(egyptian, "GULF"), gulf);
    assertEquals(inDialect(egyptian, "EG"), egyptian);
  }
});

Deno.test("the customer's own words between «» are never reworded", () => {
  assertEquals(inDialect("تمام، ضفت «حاجة حلوة للعيد» للقايمة.", "SA"), "تمام، ضفت «حاجة حلوة للعيد» للقائمة.");
  assertEquals(inDialect("تمام، هفكّرك «أكلم بتاع الدهب» النهارده الساعة 5:00.", "SA"), "تمام، بذكّرك «أكلم بتاع الدهب» اليوم الساعة 5:00.");
});

Deno.test("every guard sentence has a Gulf one, with no Egyptian word in it", () => {
  const listed = GUARD_REPLIES.map(([egyptian]) => egyptian);
  const all = [...Object.entries(claims), ...Object.entries(money)].filter(([name, v]) => name.endsWith("_REPLY") && typeof v === "string");
  assert(all.length >= 10, String(all.length));
  assertEquals(all.filter(([, v]) => !listed.includes(v as string)).map(([name]) => name), []);
  assert(listed.includes(CONFLICT_REPLY));
  assertEquals(GUARD_REPLIES.flatMap(([, gulf]) => [...gulf.matchAll(EGYPTIAN)].map((m) => `${m[0]}  ←  ${gulf}`)), []);
});
