import { assert, assertEquals } from "jsr:@std/assert@1";
import {
  ASK_UNSURE_MEMORY_SCOPE,
  askUnsureEnabled,
  detectBalanceDrift,
  detectMissingRoutines,
  detectSpendingSpikes,
  extractRecentlyAskedTopics,
  extractResolvedTopics,
  formulateSingleClarifyingQuestion,
  recordUnsureAnswer,
  unsureToAwareCandidate,
} from "./askWhenUnsure.ts";

const NOW = new Date("2026-12-18T12:00:00Z");
const daysAgoIso = (d: number) => new Date(NOW.getTime() - d * 86_400_000).toISOString();

Deno.test("4.23: ZAD_ASK_UNSURE flag defaults OFF and enables only on === '1'", () => {
  assertEquals(askUnsureEnabled(() => undefined), false);
  assertEquals(askUnsureEnabled(() => "0"), false);
  assertEquals(askUnsureEnabled(() => "true"), false);
  assertEquals(askUnsureEnabled(() => "1"), true);
});

Deno.test("4.23: detects unexplained money balance drift (more & less) and ignores within tolerance", () => {
  assertEquals(
    detectBalanceDrift({ balanceBefore: 1000, balanceNow: 997, txns: [], since: daysAgoIso(2), tolerance: 5 }),
    null,
  );
  const less = detectBalanceDrift({
    balanceBefore: 1000,
    balanceNow: 750,
    txns: [{ amount: -100, at: daysAgoIso(1) }],
    since: daysAgoIso(3),
  });
  assert(less !== null);
  assertEquals(less.topicKey, "balance_drift:less");
  assert(less.question.includes("١٥٠"));

  const more = detectBalanceDrift({
    balanceBefore: 500,
    balanceNow: 820,
    txns: [],
    since: daysAgoIso(3),
  });
  assert(more !== null);
  assertEquals(more.topicKey, "balance_drift:more");
  assert(more.question.includes("٣٢٠"));
});

Deno.test("4.23: detects sudden spending spikes while ignoring drops and non-budget/transfer txns", () => {
  const txns = [
    // مطاعم: متوسط ٤ أسابيع = 100/أسبوع، الأسبوع ده = 450
    { amount: 450, is_expense: true, category: "مطاعم", created_at: daysAgoIso(1) },
    { amount: 100, is_expense: true, category: "مطاعم", created_at: daysAgoIso(10) },
    { amount: 100, is_expense: true, category: "مطاعم", created_at: daysAgoIso(17) },
    { amount: 100, is_expense: true, category: "مطاعم", created_at: daysAgoIso(24) },
    { amount: 100, is_expense: true, category: "مطاعم", created_at: daysAgoIso(31) },
    // مواصلات: نزول في الصرف — ماينفعش يتسأل عليه
    { amount: 20, is_expense: true, category: "مواصلات", created_at: daysAgoIso(1) },
    { amount: 200, is_expense: true, category: "مواصلات", created_at: daysAgoIso(10) },
    // تحويل بره الميزانية — يتجاهل
    { amount: 5000, is_expense: true, category: "تحويلات", transfer_to: "save", counts_toward_budget: false, created_at: daysAgoIso(1) },
  ];
  const spikes = detectSpendingSpikes(txns, NOW);
  assertEquals(spikes.length, 1);
  assertEquals(spikes[0].label, "مطاعم");
  assert(spikes[0].question.includes("مطاعم"));
});

Deno.test("4.23: detects missing routines with calm non-accusatory question", () => {
  const res = detectMissingRoutines([
    { key: "water_bill", label: "فاتورة المياه", kind: "bill", expectedEveryDays: 30, daysSinceLast: 48 },
    { key: "ok_routine", label: "تمرين", kind: "routine", expectedEveryDays: 7, daysSinceLast: 8 },
  ]);
  assertEquals(res.length, 1);
  assertEquals(res[0].topicKey, "missing_routine:water_bill");
  assert(!/(نسي|أهمل|لم يأخذ)/.test(res[0].question));
});

Deno.test("4.23: formulates ONE single clarifying question and dedupes 7 days per topic", () => {
  const txns = [
    { amount: 450, is_expense: true, category: "مطاعم", created_at: daysAgoIso(1) },
    { amount: 100, is_expense: true, category: "مطاعم", created_at: daysAgoIso(10) },
    { amount: 100, is_expense: true, category: "مطاعم", created_at: daysAgoIso(17) },
    { amount: 100, is_expense: true, category: "مطاعم", created_at: daysAgoIso(24) },
    { amount: 100, is_expense: true, category: "مطاعم", created_at: daysAgoIso(31) },
  ];
  const routines = [
    { key: "milk", label: "توريد اللبن", kind: "routine" as const, expectedEveryDays: 3, daysSinceLast: 8 },
  ];

  // أول مرة: سؤال واحد فقط (الأعلى أولوية)
  const first = formulateSingleClarifyingQuestion({
    balanceDrift: { balanceBefore: 1000, balanceNow: 600, txns: [], since: daysAgoIso(2) },
    txns,
    routines,
    now: NOW,
  });
  assert(first !== null);
  assertEquals(first.topicKey, "balance_drift:less");

  // بعد سؤال الموضوع الأول خلال ٧ أيام: يتخطاه ويسأل التاني بس
  const second = formulateSingleClarifyingQuestion({
    balanceDrift: { balanceBefore: 1000, balanceNow: 600, txns: [], since: daysAgoIso(2) },
    txns,
    routines,
    recentAsks: [{ channel: `aware:${first.channelKey}`, sent_at: daysAgoIso(2) }],
    now: NOW,
  });
  assert(second !== null);
  assert(second.topicKey !== first.topicKey);

  // لو نفس الموضوع اتسأل من ٨ أيام (أكتر من ٧ أيام): مسموح يتسأل تاني لو مفيش إجابة في الذاكرة
  const asked8d = extractRecentlyAskedTopics(
    [{ channel: `aware:${first.channelKey}`, sent_at: daysAgoIso(8) }],
    NOW.getTime(),
  );
  assertEquals(asked8d.has(first.topicKey), false);

  // تحويل لـ awarePick Candidate
  const cand = unsureToAwareCandidate(first);
  assertEquals(cand.key, first.channelKey);
  assertEquals(cand.text, first.question);
});

Deno.test("4.23: saving confirmed answer to memory prevents ever re-asking the topic", async () => {
  const savedCalls: Array<{ fn: string; args: Record<string, unknown> }> = [];
  const sb = {
    rpc: (fn: string, args: Record<string, unknown>) => {
      savedCalls.push({ fn, args });
      return Promise.resolve({ data: "inserted", error: null });
    },
  };

  const saved = await recordUnsureAnswer(sb, "u1", {
    topicKey: "balance_drift:less",
    answer: "دفعت ٣٠٠ جنيه للسباك كاش",
  });
  assertEquals(saved.ok, true);
  if (!saved.ok) throw new Error("expected ok");
  assertEquals(savedCalls.length, 1);
  assertEquals(savedCalls[0].fn, "zad_memory_upsert_sourced");
  assertEquals(savedCalls[0].args.p_scope, ASK_UNSURE_MEMORY_SCOPE);
  assertEquals(savedCalls[0].args.p_user, "u1");

  const resolved = extractResolvedTopics([{ scope: ASK_UNSURE_MEMORY_SCOPE, note: saved.note }]);
  assertEquals(resolved.has("balance_drift:less"), true);

  // حتى بعد مرور أكتر من ٧ أيام، الموضوع المحفوظ في الذاكرة مابيتسألش تاني أبداً
  const q = formulateSingleClarifyingQuestion({
    balanceDrift: { balanceBefore: 1000, balanceNow: 600, txns: [], since: daysAgoIso(2) },
    recentAsks: [{ channel: "aware:unsure:balance_drift:less", sent_at: daysAgoIso(30) }],
    memories: [{ scope: ASK_UNSURE_MEMORY_SCOPE, note: saved.note }],
    now: NOW,
  });
  assertEquals(q, null);
});
