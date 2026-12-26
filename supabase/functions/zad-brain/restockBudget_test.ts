import { assert, assertEquals } from "jsr:@std/assert@1";
import { budgetCandidates, describeBudgetPlan, latestPaid, latestRatings, medicinesDue, planMedicineFirst, planOnBudget, purchasePrices } from "./restockBudget.ts";
import type { RestockVerdict } from "../_shared/restockCycle.ts";
import { intentToolHints, scopeToolsForSpecialist } from "./specialists.ts";

const v = (o: Partial<RestockVerdict>): RestockVerdict =>
  ({ due: true, cycleDays: 7, daysSinceBought: 7, essential: false, reason: "cycle", ...o });

const inventory = [
  { item_name: "عيش", verdict: v({ essential: true, cycleDays: 2, daysSinceBought: 2 }) },
  { item_name: "لبن", verdict: v({ essential: true, reason: "empty", cycleDays: 4 }) },
  { item_name: "جبنة رومي", verdict: v({ cycleDays: 10, daysSinceBought: 9 }) },
  { item_name: "شيكولاتة", verdict: v({ cycleDays: null, reason: "occasional", due: true, daysSinceBought: null }) },
  { item_name: "رز", verdict: v({ due: false, reason: "fresh" }) }, // مش مستحق ⇒ برا
  { item_name: "صابون", verdict: v({ cycleDays: 30, daysSinceBought: 30 }) }, // مستحق ومالوش سعر
];
const paid = latestPaid([
  { item_name: "عيش", price: 5, timestamp: "2026-11-01T10:00:00Z" },
  { item_name: "عيش", price: 6, timestamp: "2026-11-20T10:00:00Z" }, // الأحدث بيكسب
  { item_name: "لبن", price: 40, timestamp: "2026-11-18T10:00:00Z" },
  { item_name: "جبنه رومي", price: 90, timestamp: "2026-11-15T10:00:00Z" }, // نفس الصنف بتهجية تانية
  { item_name: "شيكولاته", price: 30, timestamp: "2026-11-10T10:00:00Z" },
  { item_name: "زيت", price: -1, timestamp: "2026-11-10T10:00:00Z" }, // سعر مش صالح ⇒ متجاهل
]);
const list = [
  { item_name: "زيت", estimated_price: 120 }, // سعر القايمة
  { item_name: "مناديل", estimated_price: null }, // مالوش سعر ⇒ «محتاج سعره»
  { item_name: "لبن", estimated_price: null }, // في القايمة والمخزن: صف واحد، بسعر البيت
];

Deno.test("latestPaid keeps the newest price per item and drops nonsense", () => {
  assertEquals(paid.get("عيش"), 6);
  assertEquals(paid.has("زيت"), false);
});

Deno.test("candidates: what's due plus the list, once each; prices only from the list or what the house paid", () => {
  const c = budgetCandidates(inventory, list, paid);
  const by = new Map(c.map((x) => [x.name, x]));
  assertEquals(c.length, 7);
  assertEquals(by.has("رز"), false);
  assertEquals(by.get("لبن")?.price, 40);
  assertEquals(by.get("لبن")?.tier, "essential");
  assertEquals(by.get("زيت")?.priceSource, "list");
  assertEquals(by.get("زيت")?.tier, "important"); // مش في المخزن بس ليه دورة معروفة
  assertEquals(by.get("مناديل")?.price, null);
  assertEquals(by.get("صابون")?.price, null);
  assertEquals(by.get("شيكولاتة")?.tier, "luxury");
});

Deno.test("essentials come first; the rest fills what's left; unpriced items are listed, never guessed", () => {
  const plan = planOnBudget(budgetCandidates(inventory, list, paid), 150);
  assertEquals(plan.buy.map((b) => b.name).slice(0, 2).sort(), ["عيش", "لبن"]);
  assertEquals(plan.spent <= 150, true);
  // ٤٦ للضروري، يفضل ١٠٤: الجبنة (٩٠) أهم من الزيت (١٢٠ مايدخلش) ومن الشيكولاتة.
  assertEquals(plan.buy.map((b) => b.name).includes("جبنة رومي"), true);
  assertEquals(plan.left, 150 - plan.spent);
  assertEquals(plan.needPrice.map((n) => n.name).sort(), ["صابون", "مناديل"]);
  assertEquals(plan.essentialsShort, []);
});

Deno.test("an essential that doesn't fit is said out loud, not dropped quietly", () => {
  const plan = planOnBudget(budgetCandidates(inventory, list, paid), 20);
  assertEquals(plan.buy.map((b) => b.name), ["عيش"]);
  assertEquals(plan.essentialsShort, [{ name: "لبن", price: 40 }]);
  const text = describeBudgetPlan(plan, "EGP");
  assertEquals(text.includes("ضروري مادخلش في الفلوس"), true);
  assertEquals(text.includes("لبن — 40 EGP"), true);
  assertEquals(text.includes("محتاج سعره"), true);
});

Deno.test("nothing due and an empty list says so", () => {
  assertEquals(describeBudgetPlan(planOnBudget([], 100), "EGP").startsWith("مفيش حاجة مستحقة"), true);
});

Deno.test("«معايا ٣٠٠ جنيه أجيب إيه؟» reaches restock_on_budget; the pantry specialist carries it", () => {
  assertEquals(intentToolHints("معايا ٣٠٠ جنيه بس اجيب ايه للبيت؟").includes("restock_on_budget"), true);
  assertEquals(intentToolHints("الفلوس قليلة اجيب ايه الاول").includes("restock_on_budget"), true);
  assertEquals(intentToolHints("صباح الخير").includes("restock_on_budget"), false);
  const tools = scopeToolsForSpecialist([{ name: "restock_on_budget" } as never, { name: "log_transaction" } as never], "pantry", null, []);
  assertEquals(tools.some((t: { name: string }) => t.name === "restock_on_budget"), true);
});

// الدوا أولاً (خط الأساس v2: كان غايب عن ٦ من ٦ خطط).
const MEDS = [{ name: "كونكور", remaining_quantity: 3, daily_dose_count: 1, units_per_dose: 1 }];
const SNACK = { name: "بسكويت", tier: "luxury" as const, daysLeft: 0, price: 40, priceSource: "list" as const };
const BREAD = { name: "عيش", tier: "essential" as const, daysLeft: 0, price: 20, priceSource: "list" as const };
const medsAt = (price: number | null) =>
  medicinesDue(MEDS, "2026-12-07", price === null ? [] : [{ item_name: "كونكور", estimated_price: price }], new Map());

Deno.test("medicine first: its money is reserved before anything else", async () => {
  const p = await planMedicineFirst([SNACK, BREAD], 120, medsAt(90), planOnBudget);
  assertEquals(p.buy.map((b) => b.name), ["كونكور", "عيش"]);
  assertEquals([p.spent, p.left], [110, 10]);
});

Deno.test("medicine first: unaffordable or unpriced medicine leaves only essentials", async () => {
  for (const meds of [medsAt(900), medsAt(null)]) {
    const p = await planMedicineFirst([SNACK, BREAD], 150, meds, planOnBudget);
    assertEquals(p.buy.map((b) => b.name), ["عيش"]);
    assert(p.skipped.some((s) => s.name === "بسكويت"));
    assert(describeBudgetPlan(p, "EGP").includes("لسه ماتغطاش"));
  }
});

Deno.test("medicine first: a well stocked medicine changes nothing", async () => {
  assertEquals(medicinesDue([{ ...MEDS[0], remaining_quantity: 60 }], "2026-12-07", [], new Map()), []);
});

// تصنيف الشرا (zad_purchase_ratings): صنفين متساويين في كل حاجة، والفلوس تكفي واحد بس.
const twins = [
  { item_name: "جبنة", verdict: v({ cycleDays: 10, daysSinceBought: 9 }) },
  { item_name: "زيتون", verdict: v({ cycleDays: 10, daysSinceBought: 9 }) },
];
const twinPaid = new Map([["جبنه", 50], ["زيتون", 50]]);
const rated = (item_name: string, rating: "necessary" | "impulse" | "disliked", updated_at = "2026-12-01T10:00:00Z") =>
  ({ item_name, rating, updated_at });
const boughtWith = (rows: ReturnType<typeof rated>[]) =>
  planOnBudget(budgetCandidates(twins, [], twinPaid, latestRatings(rows)), 50).buy.map((b) => b.name);

Deno.test("a necessary item outranks an equal one under a tight budget, whichever it is", () => {
  assertEquals(boughtWith([rated("جبنة", "necessary")]), ["جبنة"]);
  assertEquals(boughtWith([rated("زيتون", "necessary")]), ["زيتون"]);
});

Deno.test("an impulse item ranks below an equal one", () => {
  assertEquals(boughtWith([rated("جبنة", "impulse")]), ["زيتون"]);
  assertEquals(boughtWith([rated("زيتون", "impulse")]), ["جبنة"]);
});

Deno.test("a disliked due inventory item disappears from every part of the plan", () => {
  const ratings = latestRatings([rated("لبن", "disliked"), rated("صابون", "disliked"), rated("جبنه رومي", "disliked")]);
  for (const budget of [0, 150, 1000]) {
    const p = planOnBudget(budgetCandidates(inventory, [], paid, ratings), budget);
    const names = [...p.buy, ...p.skipped, ...p.essentialsShort, ...p.needPrice].map((x) => x.name);
    assertEquals(names.sort(), ["شيكولاتة", "عيش"]);
  }
});

Deno.test("a disliked item the customer wrote on the list stays, with no rating applied", () => {
  const ratings = latestRatings([rated("لبن", "disliked"), rated("زيت", "disliked")]);
  const c = budgetCandidates(inventory, list, paid, ratings);
  assertEquals(c, budgetCandidates(inventory, list, paid));
  const names = planOnBudget(c, 1000).buy.map((b) => b.name);
  assert(names.includes("لبن") && names.includes("زيت"));
});

Deno.test("several members rated the same item: the newest rating wins, in any row order", () => {
  const rows = [
    rated("جبنة", "disliked", "2026-11-01T10:00:00Z"),
    rated("جبنه", "necessary", "2026-12-01T10:00:00Z"),
  ];
  for (const order of [rows, [...rows].reverse()]) {
    assertEquals(latestRatings(order).get("جبنه"), "necessary");
    assertEquals(boughtWith(order), ["جبنة"]);
  }
});

Deno.test("budget plan warns about a recorded allergy without removing the item", () => {
  const plan = planOnBudget([
    { name: "بسكويت بالسمسم", tier: "luxury", daysLeft: 0, price: 20, priceSource: "paid" },
    { name: "رز", tier: "essential", daysLeft: 1, price: 40, priceSource: "paid" },
  ], 100);
  const text = describeBudgetPlan(plan, "EGP", ["سمسم"]);
  const warning = text.split("\n").find((l) => l.startsWith("تنبيه حساسية")) ?? "";
  if (!warning.includes("بسكويت بالسمسم (فيه سمسم)") || warning.includes("رز")) throw new Error(text);
  if (!plan.buy.some((b) => b.name === "بسكويت بالسمسم")) throw new Error("the item was removed");
  if (describeBudgetPlan(plan, "EGP").includes("تنبيه حساسية")) throw new Error("warned with no allergy");
});

Deno.test("the price the home paid comes before the saved web average", () => {
  const paid = latestPaid(purchasePrices([{ lines: [{ name: "رز", price: 320, quantity: 2 }], created_at: "2026-12-01", currency: "EGP" }], "EGP"));
  const [rice] = budgetCandidates([], [{ item_name: "رز", estimated_price: 240 }], paid);
  assertEquals([rice.price, rice.priceSource], [160, "paid"]);
  const [oil] = budgetCandidates([], [{ item_name: "زيت", estimated_price: 90 }], paid);
  assertEquals([oil.price, oil.priceSource], [90, "list"]);
  assertEquals(purchasePrices([{ lines: [{ name: "رز", price: 30 }], currency: "SAR" }], "EGP"), []);
});
