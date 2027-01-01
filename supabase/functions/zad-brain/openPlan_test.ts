import { assert, assertEquals } from "jsr:@std/assert@1";
import type { AskRow } from "./execAgentAsk.ts";
import { askedAbout, changedAnswer, mayAsk, readNeed, verdictOf, whoGoes } from "./familyQuestion.ts";
import { cutWindow } from "./homeMatter.ts";
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { buySteps, loadPlan, type OpenPlan, planQuestion, planText } from "./openPlan.ts";

const row = (question: string, answer?: string): AskRow => ({
  id: "r", status: answer ? "done" : "delivered", from_user_id: "k", to_user_id: "m", family_id: "f", created_at: "2026-12-27T10:00:00Z",
  payload: { question, answer, free: true, from_alias: "كريم", to_alias: "مريم" },
});

Deno.test("the plan is asked for in these words, and not another plan or the pantry", () => {
  assertEquals(planQuestion("إيه الخطة لبكرة؟"), { day: 1, money: false });
  assertEquals(planQuestion("عندنا إيه بعد بكرة؟"), { day: 2, money: false });
  assertEquals(planQuestion("إيه اللي خلص وإيه اللي فاضل؟ وفاضل معايا كام؟"), { day: null, money: true });
  for (const s of ["وصلنا لفين؟", "إيه اللي لسه فاضل", "فاضل إيه؟"]) assert(planQuestion(s), s);
  for (const s of ["إيه خطة الأكل؟", "إيه اللي فاضل في التلاجة؟", "فاضل معايا كام؟", "عندي إيه بكرة؟", "إيه اللي خلص من البيت؟", "خطة السفر إيه؟", "اعمل خطة توفير"]) {
    assertEquals(planQuestion(s), null, s);
  }
});

Deno.test("nothing known gives the turn back; what waits is never called done", () => {
  const empty: OpenPlan = { now: [], done: [], set: [], left: [], spent: 0, cash: 460, currency: "EGP" };
  assertEquals(planText({ day: 1, money: false }, empty, "2026-12-27"), null);
  const text = planText({ day: null, money: true }, { ...empty, done: ["مية"], left: ["يتشتري: دوا ماما"], spent: 140 }, "2026-12-27")!;
  assert(text.indexOf("مية") < text.indexOf("لسه فاضل") && text.includes("460 جنيه"), text);
  assert(planText({ day: null, money: true }, { ...empty, done: ["مية"], cash: null }, "2026-12-27")!.includes("مش متسجل"));
});

Deno.test("what is not bought yet opens an item once, and buying it closes that item alone", () => {
  assertEquals(buySteps("جبت المية بـ ١٤٠ جنيه كاش، بس لسه ماجبتش دوا ماما", []).map((s) => [s.tool, s.input.item_name]), [["add_shopping_item", "دوا ماما"]]);
  assertEquals(buySteps("لسه ماجبتش دوا ماما", ["دوا ماما"]), []);
  // As a report says it (familyReport.ts `did`).
  assertEquals(buySteps("شريت التمر والحلا", ["التمر", "الرز"]).map((s) => [s.tool, s.input.item_name]), [["complete_shopping_item", "التمر"]]);
  assertEquals(buySteps("جبت دوا ماما بـ ٩٠ جنيه", ["لبن", "دوا ماما"]).map((s) => [s.tool, s.input.item_name]), [["complete_shopping_item", "دوا ماما"]]);
  for (const s of ["جبت سيرة الموضوع", "ماجبتش دوا ماما؟", "لسه ماجبتش حاجة", "جبت لبنة"]) assertEquals(buySteps(s, ["لبن"]), [], s);
});

Deno.test("a changed answer needs the opposite of what they said, about that question", () => {
  const q = "مين يقدر يوصل ماما نادية بكرة؟", said = "مش هقدر بكرة، عندي امتحان طلع فجأة";
  assert(changedAnswer(said, [row(q, "أنا فاضية بكرة من ١٠ الصبح")], ""));
  assertEquals(changedAnswer(said, [row(q, "مش هقدر")], ""), null);
  assertEquals(changedAnswer("مش هقدر أدفع القسط الشهر ده", [row(q, "أقدر")], ""), null);
  assertEquals([verdictOf("مش مشغولة"), verdictOf("مش عارفة"), verdictOf("أقدر أوصلها")], ["yes", null, "yes"]);
});

Deno.test("who goes, the question before the order, and a need said aloud", () => {
  assertEquals(whoGoes("طب مين هيوصل ماما دلوقتي؟")?.me, false);
  assertEquals(whoGoes("مين هيوصلني بكرة؟")?.me, true);
  assertEquals(whoGoes("مين هيكسب الماتش؟"), null);
  assertEquals(askedAbout([row("مين يقدر يوصل ماما نادية بكرة؟")], "مين هيوصل ماما النهارده؟").length, 0);
  assert(mayAsk("مين يقدر يوصل ماما نادية بكرة؟ اسأل هالة ومريم"));
  assertEquals(readNeed("عندي دكتور عظام بكرة الساعة ١١ الصبح ومحتاجة حد يوصلني", "ماما نادية"), "مين يقدر يوصل ماما نادية بكرة الساعة ١١ الصبح؟");
  assertEquals(readNeed("مش محتاجة حد يوصلني", "نادية"), null);
});

Deno.test("the hours of a cut", () => {
  const now = Date.parse("2026-12-27T10:00:00Z"); // noon in Cairo
  const at = (s: string) => {
    const w = cutWindow(s, "Africa/Cairo", now);
    return w && [new Date(w.from).toISOString().slice(0, 16), new Date(w.to).toISOString().slice(0, 16)];
  };
  assertEquals(at("هتتقطع بكرة من ٩ الصبح ل ٩ بالليل"), ["2026-12-28T07:00", "2026-12-28T19:00"]);
  assertEquals(at("هيقطع النهارده من ٢ لـ٥"), ["2026-12-27T12:00", "2026-12-27T15:00"]);
  assertEquals(at("من ١٠ بالليل ل ٢"), ["2026-12-27T20:00", "2026-12-28T00:00"]);
  assertEquals(at("هتتقطع النهارده من ٦ لـ٩ الصبح"), null);
});

Deno.test("B.4: planText hides «مفيش حاجة فاضلة» while set has items", () => {
  const base: OpenPlan = { now: [], done: [], set: [], left: [], spent: 0, cash: null, currency: "SAR" };
  const withSet = planText({ day: null, money: false }, { ...base, set: ["سعد: «اللحم والخضار باخذها بكرة»"] }, "2026-12-27")!;
  assert(withSet.includes("مترتب:") && !withSet.includes("مفيش حاجة فاضلة"), withSet);

  const onlyDone = planText({ day: null, money: false }, { ...base, done: ["العيش"] }, "2026-12-27")!;
  assert(onlyDone.includes("مفيش حاجة فاضلة متسجلة عندي."), onlyDone);
});

Deno.test("what they said to «حصل؟» comes back as it was said, and silence stays waiting, never «not done»", async () => {
  const errand = (id: string, msg: string) => ({ id, from_user_id: "k", to_user_id: "m", status: "done", done_at: null, payload: { plan_key: "p", message: `- ${msg}` } });
  const data: Record<string, unknown[]> = {
    zad_agent_handoffs: [errand("e1", "اشتري الخبز"), errand("e2", "وصل الأولاد"), errand("e3", "هات الدوا")],
    zad_errand_log: [{ handoff_id: "e1", to_status: "said:not_yet" }, { handoff_id: "e2", to_status: "said:partial وصلت واحد" }],
    family_members: [["k", "كريم"], ["m", "مريم"]].map(([id, alias]) => ({ id, user_id: id, family_id: "f", alias, is_home: true, role: "member" })),
  };
  const sb = {
    rpc: () => Promise.resolve({ data: 0, error: null }),
    from: (t: string) => {
      const chain: Record<string, unknown> = new Proxy({}, {
        get: (_, k) => k === "then" ? (ok: (v: unknown) => void) => ok({ data: data[t] ?? [], error: null })
          : k === "maybeSingle" ? () => Promise.resolve({ data: t === "zad_users" ? { currency: "SAR" } : { id: "m", user_id: "m", family_id: "f", alias: "مريم" }, error: null }) : () => chain,
      });
      return chain;
    },
  } as unknown as SupabaseClient;
  const p = await loadPlan(sb, "m", { tz: "Africa/Cairo", day: null, asks: [], nowMs: Date.parse("2026-12-27T10:00:00Z") });
  assert(p);
  assertEquals(p.left.filter((l) => l.includes("الخبز") && l.includes("لسه")).length, 1);
  assertEquals(p.left.filter((l) => l.includes("وصل") && l.includes("اتعمل جزء")).length, 1);
  assertEquals(p.set.length, 1);
  assert(p.set[0].includes("هات الدوا") && p.set[0].includes("عليك"));
  assert(![...p.left, ...p.set, ...p.done].some((l) => /ماعملش|ماتعملش|ما اتعمل|اتأخر/.test(l)));
});
