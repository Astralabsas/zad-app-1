// E28 integration step 4: one brain, end to end, pure TypeScript, fakes only.
// notification -> prefilter/gate -> learned.propose (never manual, no money row) -> brain state reacts
// (cold start, rescue plan, illness tone, utility reminder). Each scenario walks the whole chain.
import { assert, assertEquals, assertNotEquals } from "jsr:@std/assert@1";
import { decideGate, knownFinancialSender, looksLikeMoneyMoved, parseGateVerdict, prefilterNotification, proposalFieldsFromVerdict, recordSenderOutcome, resetSenderCache, ruleGate, txnKindFor, utilityReminderPlan } from "./notificationGate.ts";
import { buildLearnedMoneyIntent, proposeLearnedMoney, type DoorRpc } from "./learnedMoney.ts";
import { coldStartFor, householdIllness, rescuePlanFor } from "./awareBrain.ts";
import { toneFromState } from "./tone.ts";
import { rescuePlan } from "./crisisPriority.ts";
import { customerCard } from "../_shared/customerProfile.ts";

const NOW = new Date("2026-12-02T09:00:00Z");
const SMS = "com.google.android.apps.messaging";

/** Fake door: learned.propose is a pending insert only; learned.confirm needs source=manual. */
function fakeDoor() {
  const rpcs: Array<Record<string, any>> = [];
  const moneyRows: unknown[] = [];
  const pending: unknown[] = [];
  const sb: DoorRpc = {
    rpc(_fn, args) {
      const intent = args.p_intent as Record<string, any>;
      rpcs.push(intent);
      if (intent.kind === "learned.propose") { pending.push(intent.payload); return Promise.resolve({ data: { ok: true, row_id: "pend1" }, error: null }); }
      if (intent.kind === "learned.confirm") {
        if (intent.source !== "manual") return Promise.resolve({ data: { ok: false, reason: "needs_human" }, error: null });
        moneyRows.push(pending[0]);
        return Promise.resolve({ data: { ok: true }, error: null });
      }
      return Promise.resolve({ data: { ok: false, reason: "unknown_kind" }, error: null });
    },
  };
  return { sb, rpcs, moneyRows, pending };
}

/** The server chain for one notification, as notificationIngest.ts runs it, with the model replaced by a canned reply. */
async function runNotification(door: ReturnType<typeof fakeDoor>, n: { pkg: string; title: string; text: string; modelReply: string; ignoreCache?: boolean }) {
  const rawText = `${n.title} ${n.text}`.trim();
  const rule = ruleGate(rawText, false);
  const knownSender = knownFinancialSender(n.pkg, n.title);
  const pre = prefilterNotification({ packageName: n.pkg, title: n.title, text: n.text }, NOW);
  const verdict = pre ? pre.verdict : parseGateVerdict(n.modelReply, rawText);
  const gate = rule ? "ignore" : decideGate(verdict, knownSender, looksLikeMoneyMoved(rawText), false);
  recordSenderOutcome(n.pkg, n.title, gate, NOW.getTime());
  let proposed: { ok: boolean; pendingId: string | null } | null = null;
  if (gate === "money" && verdict) {
    const f = proposalFieldsFromVerdict({ gate, verdict, parsed: {}, rawText, packageName: n.pkg, title: n.title, knownSender }) as Record<string, any>;
    proposed = await proposeLearnedMoney(door.sb, {
      userId: "u1", ingestEventId: "ev1", dedupeHash: "b".repeat(64), proposalId: null,
      txnKind: txnKindFor(verdict.kind) as "expense" | "income" | "transfer",
      amount: Number(verdict.amount ?? f.amount ?? 0), currency: verdict.currency ?? null,
      title: String(f.title ?? verdict.counterparty ?? "معاملة بنكية"), category: "أخرى",
      merchant: verdict.counterparty ?? null, confidence: verdict.confidence, fromKnownBank: knownSender !== null,
    });
  }
  return { gate, verdict, pre, knownSender, proposed };
}

const EG_DEBIT = { pkg: SMS, title: "CIB", text: "تم خصم 350.50 ج.م من بطاقتك المنتهية 1234 لدى كارفور", modelReply: '{"kind":"debit","amount":350.5,"currency":"EGP","counterparty":"Carrefour","confidence":0.92}' };
const SALARY = { pkg: SMS, title: "NBE", text: "تم إيداع 9000 ج.م راتب في حسابك", modelReply: '{"kind":"credit","amount":9000,"currency":"EGP","counterparty":"Employer","confidence":0.95}' };

Deno.test("1. new customer: two notifications go through the gate as pending proposals, cold start asks only pay_day/income, silent learning ends after 2", async () => {
  resetSenderCache();
  const door = fakeDoor();
  // brand-new profile: nothing known
  const card = customerCard(null, { name: null, gender: null, familyRole: null });
  const coldAsk = card.cold_start_ask as string[];
  assertEquals(coldAsk, ["income_source", "pay_day"]);

  let seen = 0;
  const c0 = coldStartFor(coldAsk, seen);
  assert(c0.active && c0.silentLearning);
  assertEquals(c0.ask, ["income_source", "pay_day"]);

  for (const n of [EG_DEBIT, SALARY]) {
    const r = await runNotification(door, n);
    assertEquals(r.gate, "money");
    assertEquals(r.proposed?.ok, true);
    seen++;
    // during silent learning the brain stays within the two cold-start questions
    const cs = coldStartFor(coldAsk, seen);
    for (const k of cs.ask) assert(["income_source", "pay_day"].includes(k));
    assert(cs.ask.length <= 2);
  }
  // chain result: only proposals, never manual, never a money row
  assertEquals(door.rpcs.map((i) => i.kind), ["learned.propose", "learned.propose"]);
  for (const i of door.rpcs) { assertNotEquals(i.source, "manual"); assertEquals(i.source, "bank"); }
  assertEquals(door.moneyRows.length, 0);
  // after 2 notifications silent learning ends, questions still limited (profile still empty)
  const c2 = coldStartFor(coldAsk, seen);
  assertEquals(c2.silentLearning, false);
  assert(c2.active);
  // once both essentials are answered cold start is over entirely
  assertEquals(coldStartFor([], seen).active, false);
  // human confirm is the only thing that writes
  const confirm = await door.sb.rpc("zad_commit_intent", { p_intent: { kind: "learned.confirm", source: "model" } });
  assertEquals((confirm.data as any).ok, false);
  assertEquals(door.moneyRows.length, 0);
  await door.sb.rpc("zad_commit_intent", { p_intent: { kind: "learned.confirm", source: "manual" } });
  assertEquals(door.moneyRows.length, 1);
});

Deno.test("2a. outflows exceed cash: late salary notification is only a proposal, rescue plan puts medicine/rent first, restaurant deferred, calm tone, suggestion only", async () => {
  resetSenderCache();
  const door = fakeDoor();
  // salary-day notification is late: it arrives, becomes a pending proposal, cash is unchanged until a human confirms
  const r = await runNotification(door, SALARY);
  assertEquals(r.proposed?.ok, true);
  assertEquals(door.moneyRows.length, 0);

  const items = [
    { title: "إيجار", amount: 4000, kind: "rent", next_due: "2026-12-05" },
    { title: "قسط سيارة", amount: 2500, kind: "installment", next_due: "2026-12-08" },
    { title: "دوا الضغط", amount: 600, kind: "medicine", next_due: "2026-12-03" },
    { title: "مطعم", amount: 700, kind: "restaurant", next_due: "2026-12-06" },
  ];
  const committed = items.reduce((s, i) => s + i.amount, 0); // 7800
  const available = 5000 - committed; // cash 5000 < committed 7800
  const plan = rescuePlanFor({ available, committed, daysLeft: 20, items });
  assert(plan);
  assertEquals(plan!.suggestion_only, true);
  assertEquals(plan!.payNow[0].kind, "medicine");
  assertEquals(plan!.payNow[1].kind, "rent");
  assertEquals(plan!.defer.map((o) => o.name), ["مطعم"]);
  assertEquals(plan!.uncovered.map((o) => o.kind), ["installment"]);
  assertEquals(plan!.shortfall, 2500);
  // the plan carries no money intent of any kind
  assert(!("intent" in plan!) && !("kind" in plan!) && !("intents" in plan!));
  assertEquals(door.rpcs.filter((i) => i.kind !== "learned.propose").length, 0);

  // no illness: not gentle on its own, mode stays calm/normal
  const calmTone = toneFromState({ load: null, circumstanceMode: null, txns: [], timeZone: "Africa/Cairo", illness: householdIllness({ medicines: [], appointments: [], now: NOW }), now: NOW });
  assert(["calm", "normal"].includes(calmTone.mode));

  // the salary is confirmed by a human: runway is no longer over, plan disappears
  await door.sb.rpc("zad_commit_intent", { p_intent: { kind: "learned.confirm", source: "manual" } });
  assertEquals(door.moneyRows.length, 1);
  assertEquals(rescuePlanFor({ available: 5000 + 9000 - committed, committed, daysLeft: 20, items }), null);
});

Deno.test("2b. same crisis with an antibiotic course or a medical appointment: tone is gentle", () => {
  const antibiotic = [{ category: "مضاد حيوي", is_recurring: false, is_private: false, remaining_quantity: 10, daily_dose_count: 2, created_at: "2026-11-30T10:00:00Z" }];
  const appt = [{ kind: "medical", starts_at: "2026-12-03T10:00:00Z", status: "scheduled" }];
  for (const [medicines, appointments] of [[antibiotic, []], [[], appt]] as const) {
    const illness = householdIllness({ medicines, appointments, now: NOW });
    assertEquals(illness, true);
    const tone = toneFromState({ load: null, circumstanceMode: null, txns: [], timeZone: "Africa/Cairo", illness, now: NOW });
    assertEquals(tone.mode, "gentle");
    assert(tone.reasons.length > 0);
  }
  // a chronic or private medicine does not count
  assertEquals(householdIllness({ medicines: [{ ...antibiotic[0], is_private: true }, { category: "ضغط", is_recurring: true, is_private: false, remaining_quantity: 30, daily_dose_count: 1, created_at: "2026-11-30T10:00:00Z" }], appointments: [], now: NOW }), false);
  // the rescue ordering itself does not depend on tone
  const p = rescuePlan(5000, [{ name: "مطعم", amount: 700, kind: "other" }, { name: "دوا", amount: 600, kind: "medicine" }, { name: "إيجار", amount: 9000, kind: "rent" }]);
  assertEquals(p.payNow[0].kind, "medicine");
  assertEquals(p.defer.map((o) => o.name), ["مطعم"]);
});

Deno.test("3. electricity bill SMS: prefilter makes a bill_reminder with a 3-day lead and no money is written", async () => {
  resetSenderCache();
  const door = fakeDoor();
  const n = { pkg: SMS, title: "الكهرباء", text: "فاتورة الكهرباء لشهر نوفمبر 612 جنيه، آخر موعد للسداد 20/12/2026", modelReply: "SHOULD NOT BE CALLED" };
  const r = await runNotification(door, n);
  assertEquals(r.pre?.decision, "reminder");
  assertEquals(r.gate, "reminder");
  assertEquals(r.pre?.utility?.type, "electricity");
  assertEquals(r.pre?.utility?.dueDate, "2026-12-20");
  assertEquals(r.pre?.utility?.remindOn, "2026-12-17");
  assertEquals(utilityReminderPlan(`${n.title} ${n.text}`, NOW)?.remindOn, "2026-12-17");
  assertEquals(r.proposed, null);
  assertEquals(door.rpcs.length, 0);
  assertEquals(door.moneyRows.length, 0);
  // a bill reminder is not a notification the brain learned money from: no proposal, so cold start is unaffected by money
  assertEquals(coldStartFor(["pay_day"], 5).active, true);
});

Deno.test("4. shared pasted bank text never trains the sender-ignore cache and still reaches the gate", async () => {
  resetSenderCache();
  const door = fakeDoor();
  // five shared texts that the gate ignored must not poison the next pasted bank text
  for (let i = 0; i < 5; i++) recordSenderOutcome("zad.shared_text", "", "ignore", NOW.getTime());
  const r = await runNotification(door, { pkg: "zad.shared_text", title: "", text: "تم خصم 350.50 ج.م من بطاقتك المنتهية 1234 لدى كارفور", modelReply: EG_DEBIT.modelReply });
  assertEquals(r.pre, null); // not short-circuited by sender_cache
  assertEquals(r.gate, "money"); // reached the gate and classified
  assertEquals(r.proposed?.ok, true);
  assertEquals(door.rpcs[0].source, "model"); // unknown sender => model, never manual
  assertEquals(door.moneyRows.length, 0);
  // even plain chatter pasted again is still sent to the model
  assertEquals(prefilterNotification({ packageName: "zad.shared_text", title: "", text: "اجتماع بكرة الساعة ٥" }, NOW), null);
  resetSenderCache();
});

Deno.test("5. unknown traits (no kids, no profile): defaults, nothing asked beyond cold start, neutral tone", () => {
  const card = customerCard({ kids_count: 0 } as never, { name: null, gender: null, familyRole: null });
  const cs = coldStartFor(card.missing_important, 3);
  for (const k of cs.ask) assert(["income_source", "pay_day"].includes(k), k);
  assert(cs.ask.length <= 2);
  assertEquals(cs.silentLearning, false);
  assertEquals(card.gender, null);
  assertEquals(card.zad_voice, "female"); // default voice, no guessing
  const tone = toneFromState({ load: null, circumstanceMode: null, txns: [], timeZone: "UTC", illness: false, now: NOW });
  assertEquals(tone.mode, "normal");
  assertEquals(rescuePlanFor({ available: 1000, committed: 0, daysLeft: 20, items: [] }), null);
});

// ───────── gaps found while writing the scenarios ─────────
Deno.test("index.ts feeds coldStartFor customer.cold_start_ask so a new customer is asked both income_source and pay_day", () => {
  const card = customerCard(null, { name: null, gender: null, familyRole: null });
  const cs = coldStartFor(card.cold_start_ask, 0);
  assertEquals(cs.ask, ["income_source", "pay_day"]);
});
