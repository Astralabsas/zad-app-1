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

// المسار العام بيوصّل حوالي ١٢ أداة؛ الجُمل دي كانت بتاخد رد عام من غير الأداة (قياس ٢٠/١٢/٢٠٢٦).
const EVERYDAY: Record<string, string> = {
  set_life_goal: "عايز أبدأ أحوش 5000 ريال قبل العيد", month_end: "كم باقي عندي لحد الراتب؟",
  end_life_circumstance: "رجّع كل حاجة زي ما كانت", buy_talk: "عايز أشتري لابتوب بـ 10 آلاف، ينفع؟",
  household_resilience: "مش هنعدّي الشهر ده، الوضع صعب", area_trends: "إيه اللي بيتطلب أكتر؟",
  get_nearby_deals: "فين ألاقي أرخص رز في المنطقة؟", priority_plan: "ميعاد الدكتور مع الامتحان",
  set_family_relation: "سارة بنتي، سجلها عندك", quiet_reason: "ليه ما وصلنيش تنبيه فاتورة الكهربا؟",
  family_digest: "العيال عاملين إيه الأسبوع ده؟", record_care_check: "قست الضغط الصبح",
  check_price_trend: "سعر الأرز زاد ولا نزل؟", delete_obligation: "التزام الجمعية خلص شيله",
  delete_transaction: "ده تكرار، امسحه من الفواتير", set_app_setting: "شغل خاصية التنبيهات",
  delete_document: "خلصت مع عقد الإيجار، شيله", ask_partner_pantry: "اسأل ماما عندها رز؟",
  log_decision: "اتفقنا نلغي السفرية السنة دي", propose_next_month_budget: "جهزلي ميزانية الشهر القادم",
  emergency_card: "وريني كارت الطوارئ بتاعي", query_family: "كم عدد أفراد عيلتي؟", set_broke_mode: "أنا فلست خلاص",
  restore_deleted: "رد لي موعد الدكتور اللي انحذف", open_support_ticket: "التطبيق بطيء جداً",
  set_sleep_window: "ممنوع تنبيهات بين 12 و 7", weekly_savings_plan: "عايز خطة توفير أسبوعية",
};

Deno.test("everyday wording reaches its tool, ordinary messages get none of them", () => {
  for (const [tool, t] of Object.entries(EVERYDAY)) assertEquals(intentToolHints(t).includes(tool), true, `${tool}: ${t}`);
  for (const t of ORDINARY) assertEquals(intentToolHints(t).filter((x) => x in EVERYDAY), [], t);
});
