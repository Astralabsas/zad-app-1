import { assert, assertEquals } from "jsr:@std/assert@1";
import { type OccasionPlanInput, occasionPlan } from "./occasionPlan.ts";
import { occasionPlanAsk } from "./occasions.ts";
import { intentToolHints } from "./specialists.ts";

const mama = { userId: "u-m", memberId: "m-m", alias: "ماما", role: "mother", chatId: null };
const ahmed = { userId: "u-a", memberId: "m-a", alias: "أحمد", role: "brother", chatId: null };
const base: OccasionPlanInput = {
  person: "ماما", budget: null, today: "2026-12-19", partners: [mama, ahmed], available: 4000, currency: "EGP",
  rows: [{ occasion: "birthday", occasion_for: "ماما", occasion_md: "12-29" }], tastes: [{ item: "الورد", liked: true }], notes: [],
};

Deno.test("plan: date, own gift budget, taste, and helpers without the person it is for", () => {
  const t = occasionPlan(base);
  assert(t.includes("29 ديسمبر (بعد 10 يوم)"), t);
  assert(t.includes("200 EGP"), t);
  assert(t.includes("بيحب: الورد"));
  assert(t.includes("ممكن يساعدوا: أحمد\n"), t);
});

Deno.test("plan: no confirmed budget means no suggested number; unknown taste is asked about", () => {
  const t = occasionPlan({ ...base, available: null, tastes: [], rows: [], partners: [] });
  assert(t.includes("مفيش رقم مؤكد") && t.includes("ذوقه مش معروف") && t.includes("اليوم مش متسجّل") && t.includes("للعميل لوحده"), t);
  assert(!t.includes("EGP"));
  assert(occasionPlan({ ...base, budget: 350 }).includes("350 EGP (هو اللي قالها)"));
});

Deno.test("morning ask: someone else's birthday exactly 10 days ahead, never the customer's own", () => {
  assertEquals(occasionPlanAsk(base.rows, "2026-12-19")?.for, "ماما");
  assertEquals(occasionPlanAsk(base.rows, "2026-12-20"), null);
  assertEquals(occasionPlanAsk([{ occasion: "birthday", occasion_for: null, occasion_md: "12-29" }], "2026-12-19"), null);
  assertEquals(occasionPlanAsk([{ occasion: "birthday", occasion_for: "سارة", occasion_md: "12-29" }], "2026-12-19", ["ساره"]), null);
});

Deno.test("«أعمل مفاجأة لماما» and gift questions offer plan_occasion; a plain date does not", () => {
  for (const m of ["عايز أعمل مفاجأة لماما", "أجيب إيه هدية لأحمد؟", "نجهز لعيد ميلاد موني"]) {
    assert(intentToolHints(m).includes("plan_occasion"), m);
  }
  assert(!intentToolHints("عيد ميلاد مراتي ١٢ مارس").includes("plan_occasion"));
});
