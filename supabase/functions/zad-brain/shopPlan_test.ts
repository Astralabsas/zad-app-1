import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { inDialect } from "../_shared/gulfWording.ts";
import { asksShopPlan, type ShopPlan, shopPlanText } from "./shopPlan.ts";

Deno.test("the whole list is asked for in many ways", () => {
  for (const q of [
    "اعملي خطة شراء للبيت", "أشتري إيه ومنين؟", "اشتري ايه النهارده ومنين من المحلات اللي جنبي وايه الارخص", "إيه الناقص الضروري وأجيبه منين؟",
    "قولي ايه اللي ناقص ومن أرخص محل", "عايز قايمة مشتريات بالأرخص", "وش أشتري ومن وين؟", "وش ناقصنا ومن أي محل أرخص", "نجيب إيه من السوبر ماركت؟",
    "ناقصني إيه وأقرب محل فين",
  ]) assert(asksShopPlan(q), q);
});

Deno.test("everyday sentences that are not the list", () => {
  for (const q of [
    "ألاقي الزيت فين؟", "أرخص مكان للبن فين", "اشتريت عيش من المحل", "أشتري إيه هدية لماما ومنين؟", "ناقصني فلوس أجيبها منين", "الدوا الناقص أجيبه منين؟",
    "فين المحل اللي روحناه امبارح", "إيه الخطة لبكرة؟", "عايز أشتري موبايل منين؟", "أشتري إيه ألبسه في الفرح ومنين هدوم", "الورق ناقص توقيع", "ضيف لبن على القايمة",
    "مين هيروح السوبر ماركت؟", "إيه أرخص تلاجة", "قايمة المشتريات اتمسحت",
  ]) assert(!asksShopPlan(q), q);
});

const plan = (p: Partial<ShopPlan>): ShopPlan => ({ medicines: [], low: [], listed: [], more: [], currency: "جنيه", near: [], pointHours: 2, ...p });

Deno.test("each thing has its cheapest shop and source, or says it is not known", () => {
  const text = shopPlanText(plan({
    medicines: ["زادوفين"],
    low: [{ name: "رز", best: { shop: "ماركت النور", price: 32, from: "عرض لحد 2027-01-02", what: "رز ١ كيلو" }, paid: { price: 35, at: "2026-12-10T10:00:00Z" } }, { name: "سكر" }],
    listed: [{ name: "زيت", best: { shop: "ماركت النور", price: 80, from: "من فواتير عملاء زاد" } }],
    near: [{ name: "ماركت النور فرع البحر", distance_meters: 320 }, { name: "بقالة الورد", distance_meters: 1400 }],
  }), true);
  assert(text.startsWith("الأول الدوا"));
  assertStringIncludes(text, "• رز: أرخص سعر أعرفه 32 جنيه في ماركت النور («رز ١ كيلو»)، عرض لحد 2027-01-02، وفيه فرع قريب منك. آخر مرة اتدفع فيه 35 جنيه يوم 2026-12-10");
  assertStringIncludes(text, "• سكر: سعره مش معروف عندي");
  assertStringIncludes(text, "لو مشوار واحد: ماركت النور، فيه 2 من 3");
  assertStringIncludes(text, "• بقالة الورد، حوالي 1.4 كم");
});

Deno.test("no place, an old place, no shops around, and nothing to buy are four different answers", () => {
  const low = [{ name: "رز" }];
  assertStringIncludes(shopPlanText(plan({ low, pointHours: null }), true), "شارك موقعك هنا");
  assertStringIncludes(shopPlanText(plan({ low, pointHours: null }), false), "«القريب منك»");
  assertStringIncludes(shopPlanText(plan({ low, pointHours: 75, near: [{ name: "أ", distance_meters: 10 }] }), true), "من 3 أيام");
  assertStringIncludes(shopPlanText(plan({ low }), true), "مالقيتش");
  assertStringIncludes(shopPlanText(plan({}), true), "مفيش حاجة ناقصة");
});

Deno.test("in Gulf words, with names as they are", () => {
  const said = inDialect(shopPlanText(plan({ medicines: ["زادوفين"], low: [{ name: "عيش بلدي" }], pointHours: null }), true), "SA", ["زادوفين", "عيش بلدي"]);
  assertStringIncludes(said, "• عيش بلدي: سعره مو معروف عندي");
  assertStringIncludes(said, "ومو عارف مكانك");
});

Deno.test("a distance the map did not measure is not said", () => {
  assertStringIncludes(shopPlanText(plan({ low: [{ name: "رز" }], near: [{ name: "بقالة الورد", distance_meters: 0 }] }), true) + "\n", "• بقالة الورد\n");
});
