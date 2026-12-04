import { assert, assertEquals } from "jsr:@std/assert@1";
import { coldStartFor, coldStartRule, householdIllness, outflowsFromCommitted, rescuePlanFor, rescuePlanForUser, rescueRule } from "./awareBrain.ts";
import { buildChatSystemPrompt } from "./index.ts";
import { toneFromState } from "./tone.ts";

const NOW = new Date("2026-12-02T12:00:00Z");
const DAY = 86400000;
const iso = (offsetDays: number) => new Date(NOW.getTime() + offsetDays * DAY).toISOString();

import { NEVER_ASK_PAY_RULE } from "./coldStartAsk.ts";
import { buildGroqSystemPrompt } from "./groqPrompt.ts";
import { buildSystemPrompt } from "./index.ts";

Deno.test("cold start wiring: new customer gets at most the two essentials and silent learning", () => {
  const p = coldStartFor(["gender", "pay_day", "income_source", "preferred_name"], 0);
  assertEquals(p, { active: true, ask: ["income_source", "pay_day"], silentLearning: true });
  assertEquals(coldStartFor(["gender"], 5), { active: false, ask: [], silentLearning: false });
  assertEquals(coldStartFor(undefined, null).ask, []);
});

Deno.test("cold start wiring: the prompt asks nothing itself and drops the name/gender and generic asks", () => {
  const cold = coldStartFor(["preferred_name", "gender", "pay_day", "income_source", "city"], 0);
  const snap = { customer: { missing_important: ["preferred_name", "gender", "pay_day", "income_source", "city"] }, cold_start: cold };
  const prompt = buildChatSystemPrompt(snap);
  assert(prompt.includes("**بداية العميل (cold_start)**"));
  assert(prompt.includes("ماتسألش من نفسك أي سؤال عنه"));
  assert(!prompt.includes("income_source، pay_day"));
  assert(!prompt.includes("الاسم والنوع ليهم علاقة بكل رد"), "no third question during cold start");
  assert(!prompt.includes("اسأل عنها **سؤال واحد خفيف**"));
  const warm = buildChatSystemPrompt({ customer: snap.customer, cold_start: { active: false, ask: [], silentLearning: false } });
  assert(!warm.includes("بداية العميل (cold_start)"));
  assert(warm.includes("الاسم والنوع ليهم علاقة بكل رد"), "outside cold start nothing changed");
  assert(warm.includes(NEVER_ASK_PAY_RULE), "never ask pay/income, cold or warm");
  assert(prompt.includes(NEVER_ASK_PAY_RULE));
  assert(buildGroqSystemPrompt(snap, "", "").includes(NEVER_ASK_PAY_RULE));
  assert(buildSystemPrompt(snap).includes(NEVER_ASK_PAY_RULE));
});

const items = [
  { title: "إيجار", amount: 6000, kind: "rent", next_due: "2026-12-05" },
  { title: "نتفليكس", amount: 200, kind: "subscription", next_due: "2026-12-06" },
  { title: "قسط", amount: 1500, kind: "installment", next_due: "2026-12-10" },
];

Deno.test("rescue wiring: crisis only when the cycle's commitments exceed cash (available + committed)", () => {
  // available = remaining - committed: -3000 + 7700 = 4700 cash against 7700 committed.
  const plan = rescuePlanFor({ available: -3000, committed: 7700, daysLeft: 10, items });
  assert(plan);
  assertEquals(plan!.crisis, true);
  assertEquals(plan!.suggestion_only, true);
  assertEquals(plan!.payNow.map((o) => o.name), ["قسط"]);
  assertEquals(plan!.uncovered.map((o) => o.name), ["إيجار"]);
  assertEquals(plan!.defer.map((o) => o.name), ["نتفليكس"]);
  assertEquals(plan!.shortfall, 6000);
});

Deno.test("rescue wiring: no plan when money covers it, or when the balance is unknown", () => {
  assertEquals(rescuePlanFor({ available: 500, committed: 7700, daysLeft: 10, items }), null);
  assertEquals(rescuePlanFor({ available: null, committed: 7700, daysLeft: 10, items }), null);
  assertEquals(rescuePlanFor({ available: -10, committed: 0, daysLeft: 10, items: [] }), null);
  assertEquals(outflowsFromCommitted([{ title: "x", amount: 0, kind: "rent" }]).length, 0);
  assertEquals(outflowsFromCommitted([{ title: "؟", amount: 5, kind: "unknown-kind" }])[0].kind, "other");
});

Deno.test("rescue wiring: the prompt rule is a suggestion, never an execution, and absent without a crisis", () => {
  const plan = rescuePlanFor({ available: -3000, committed: 7700, daysLeft: 10, items });
  const rule = rescueRule({ rescue_plan: plan });
  assert(rule.includes("اقتراح بس") && rule.includes("ماتنفّذش"));
  assertEquals(rescueRule({}), "");
  assert(buildChatSystemPrompt({ rescue_plan: plan }).includes("**خطة الإنقاذ (rescue_plan)**"));
  assert(!buildChatSystemPrompt({}).includes("rescue_plan"));
});

const abx = { category: "مضاد حيوي", is_recurring: false, is_private: false, remaining_quantity: 10, daily_dose_count: 2, created_at: iso(-3) };

Deno.test("illness: an active open antibiotic course counts", () => {
  assertEquals(householdIllness({ medicines: [abx], appointments: [], now: NOW }), true);
});

Deno.test("illness: chronic, private, unknown-privacy, finished or old courses do not count", () => {
  const no = (m: object) => householdIllness({ medicines: [{ ...abx, ...m }], appointments: [], now: NOW });
  assertEquals(no({ category: "مزمن" }), false);
  assertEquals(no({ category: "عام" }), false, "is_recurring default false alone is not a course");
  assertEquals(no({ is_recurring: true }), false);
  assertEquals(no({ is_private: true }), false);
  assertEquals(no({ is_private: undefined }), false);
  assertEquals(no({ remaining_quantity: 0 }), false);
  assertEquals(no({ created_at: iso(-30) }), false);
  assertEquals(householdIllness({ medicines: null, appointments: null, now: NOW }), false);
});

Deno.test("illness: medical appointment within 2 days either side counts; others do not", () => {
  const appt = (kind: string, d: number, status?: string) => householdIllness({ medicines: [], appointments: [{ kind, starts_at: iso(d), status }], now: NOW });
  assertEquals(appt("medical", 1.5), true);
  assertEquals(appt("medical", -1.5), true);
  assertEquals(appt("medical", 3), false);
  assertEquals(appt("medical", -3), false);
  assertEquals(appt("work", 0), false);
  assertEquals(appt("medical", 0, "cancelled"), false);
});

Deno.test("illness feeds tone: gentle with the flag, normal without", () => {
  const base = { load: null, circumstanceMode: "normal", txns: [], timeZone: "UTC", now: NOW };
  assertEquals(toneFromState({ ...base, illness: true }).mode, "gentle");
  assertEquals(toneFromState({ ...base, illness: false }).mode, "normal");
});

Deno.test("rescue_plan action: reads zad_budget_state for the caller only and returns the plan", async () => {
  const calls: unknown[] = [];
  const sb = (data: unknown) => ({
    rpc: (fn: string, args: Record<string, unknown>) => {
      calls.push([fn, args]);
      return Promise.resolve({ data, error: null });
    },
  });
  const plan = await rescuePlanForUser(sb({ available: -3000, committed: 7700, days_left: 10, committed_items: items }), "u1");
  assertEquals(plan, rescuePlanFor({ available: -3000, committed: 7700, daysLeft: 10, items }));
  assertEquals(plan?.suggestion_only, true);
  assertEquals(calls, [["zad_budget_state", { p_user: "u1" }]]);
  assertEquals(await rescuePlanForUser(sb({ available: 500, committed: 7700, days_left: 10, committed_items: items }), "u1"), null);
  const index = await Deno.readTextFile(new URL("./index.ts", import.meta.url));
  assert(index.includes('body.action === "rescue_plan"'));
});
