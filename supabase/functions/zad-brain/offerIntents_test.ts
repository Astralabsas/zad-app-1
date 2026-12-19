import { assertEquals } from "jsr:@std/assert@1";
import { intentToolHints } from "./specialists.ts";

// جُمل عملاء عادية كانت الأداة مابتوصلش فيها للموديل (قياس ١٩/١٢/٢٠٢٦).
const OFFERED: Record<string, string[]> = {
  family_council: ["سو تصويت للبيت وين نطلع اليوم", "اعمل استفتاء للكل على لون الدهان الجديد", "خلينا نقرر سوا هنعمل ايه في العيد"],
  assign_driver_trip: ["خل السواق يودي الوالدة للسوق", "أبغى السائق يروح ياخدني من المطار"],
  set_monthly_limit: ["ممكن تحط سقف للصرف الشهر ده؟", "مش عايز اصرف اكتر من مبلغ معين"],
  start_new_budget_cycle: ["المرتب نزل ابدأ حسابات الشهر الجديد", "نزل الراتب ابدأ ميزانية الشهر", "ريست للميزانية، الراتب وصل", "بلش شهر جديد، نزل الراتب"],
  plan_occasion: ["نبي نجهز حفلة تخرج لاخوي", "رتبلي كل حاجة لسبوع ابن اختي"],
  cover_for_away: ["ماما تعبانة، مين هيعمل الاكل بدالها؟", "بابا مش موجود مين هيودي العيال التمرين؟"],
  compare_travel: ["عندي حجزين فندق في شرم، الأول 1500 والثاني 1450، قولي مين اللي يوفر فلوس", "لقيت تذاكر على القطرية بـ 4000 وعلى الاتحاد بـ 3800، وش اختار؟", "وش الأوفر من بين هالفنادق؟"],
};
const ORDINARY = [
  "صباح الخير", "صرفت 200 في السوبر ماركت", "العيش خلص", "دفعت فاتورة الكهربا", "راتب السواق يروح يوم 5",
  "كام باقي من الميزانية؟", "فكرني بميعاد الدكتور بكرة", "الجو عامل ايه النهاردة", "انهي لبن ارخص؟", "عايز اسافر اسكندرية", "الراتب نزل 9000",
];

Deno.test("ordinary customer sentences offer the tool they ask for, and nothing else does", () => {
  const prev = ["ZAD_TRAVEL_COMPARE", "ZAD_AWAY_COVER"].map((k) => [k, Deno.env.get(k)] as const);
  for (const [k] of prev) Deno.env.set(k, "1");
  try {
    for (const [tool, texts] of Object.entries(OFFERED)) {
      for (const t of texts) assertEquals(intentToolHints(t).includes(tool), true, `${tool}: ${t}`);
    }
    for (const t of ORDINARY) assertEquals(intentToolHints(t).filter((x) => x in OFFERED), [], t);
  } finally {
    for (const [k, v] of prev) if (v === undefined) Deno.env.delete(k); else Deno.env.set(k, v);
  }
});
