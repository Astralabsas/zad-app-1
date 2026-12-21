import { assert, assertEquals } from "jsr:@std/assert@1";
import { pickRunner, type RunnerCandidate } from "./errandWhy.ts";

const nowIso = "2026-12-21T10:00:00Z";

const baseCand: RunnerCandidate = {
  userId: "u1",
  alias: "أحمد",
  isMinor: false,
  canRun: true,
  openErrands: 0,
  doneLast7d: 0,
  declinedSameItem30d: 0,
};

Deno.test("exclusions: sender, isMinor, !canRun, awayUntilIso > now", () => {
  // Sender excluded
  assertEquals(
    pickRunner([{ ...baseCand, userId: "sender" }], "sender", nowIso),
    null,
  );

  // Minor excluded
  assertEquals(
    pickRunner([{ ...baseCand, isMinor: true }], "sender", nowIso),
    null,
  );

  // Cannot run excluded
  assertEquals(
    pickRunner([{ ...baseCand, canRun: false }], "sender", nowIso),
    null,
  );

  // Away in future excluded
  assertEquals(
    pickRunner(
      [{ ...baseCand, awayUntilIso: "2026-12-21T11:00:00Z" }],
      "sender",
      nowIso,
    ),
    null,
  );

  // Away in past included
  const res = pickRunner(
    [{ ...baseCand, awayUntilIso: "2026-12-21T09:00:00Z" }],
    "sender",
    nowIso,
  );
  assert(res !== null);
  assertEquals(res.userId, "u1");
});

Deno.test("fairness: doneLast7d decides when openErrands are equal", () => {
  const cands: RunnerCandidate[] = [
    { ...baseCand, userId: "u1", openErrands: 1, doneLast7d: 5 },
    { ...baseCand, userId: "u2", openErrands: 1, doneLast7d: 1 },
  ];
  const res = pickRunner(cands, "sender", nowIso);
  assert(res !== null);
  assertEquals(res.userId, "u2");
});

Deno.test("declined same item 30d pushes score down", () => {
  const cands: RunnerCandidate[] = [
    {
      ...baseCand,
      userId: "u1",
      openErrands: 0,
      declinedSameItem30d: 2,
    }, // score: 8
    {
      ...baseCand,
      userId: "u2",
      openErrands: 1,
      declinedSameItem30d: 0,
    }, // score: 3
  ];
  const res = pickRunner(cands, "sender", nowIso);
  assert(res !== null);
  assertEquals(res.userId, "u2");
  assertEquals(res.why, "أحمد الأنسب دلوقتي عشان الطلبات تتوزع بالعدل");
});

Deno.test("prefersNot pushes down but still picked if alone", () => {
  const aloneCand: RunnerCandidate[] = [
    { ...baseCand, userId: "u1", prefersNotErrands: true },
  ];
  const resAlone = pickRunner(aloneCand, "sender", nowIso);
  assert(resAlone !== null);
  assertEquals(resAlone.userId, "u1");

  const multipleCands: RunnerCandidate[] = [
    { ...baseCand, userId: "u1", prefersNotErrands: true }, // score 5
    { ...baseCand, userId: "u2", prefersNotErrands: false }, // score 0
  ];
  const resMultiple = pickRunner(multipleCands, "sender", nowIso);
  assert(resMultiple !== null);
  assertEquals(resMultiple.userId, "u2");
});

Deno.test("passes-near beats 1 open errand", () => {
  const cands: RunnerCandidate[] = [
    {
      ...baseCand,
      userId: "u1",
      openErrands: 1,
      passesNearShopAtIso: "2026-12-21T12:00:00Z",
    }, // score: 3 - 6 = -3
    {
      ...baseCand,
      userId: "u2",
      openErrands: 0,
      passesNearShopAtIso: null,
    }, // score: 0
  ];
  const res = pickRunner(cands, "sender", nowIso);
  assert(res !== null);
  assertEquals(res.userId, "u1");
});

Deno.test("passes-near outside 6h ignored", () => {
  const cands: RunnerCandidate[] = [
    {
      ...baseCand,
      userId: "u1",
      openErrands: 0,
      passesNearShopAtIso: "2026-12-21T17:00:00Z",
    }, // 7h later -> ignored (score 0)
    {
      ...baseCand,
      userId: "u2",
      openErrands: 0,
      passesNearShopAtIso: "2026-12-21T12:00:00Z",
    }, // 2h later -> score -6
  ];
  const res = pickRunner(cands, "sender", nowIso);
  assert(res !== null);
  assertEquals(res.userId, "u2");
  // 7h away counts for nothing: a plain candidate listed first still wins the tie.
  const later = pickRunner([{ ...baseCand, userId: "u3", openErrands: 0 }, cands[0]], "sender", nowIso);
  assertEquals(later?.userId, "u3");
  assert(!later?.why.includes("معدّي"));
});

Deno.test("timezone formatting for Africa/Cairo and Asia/Riyadh", () => {
  const cand: RunnerCandidate = {
    ...baseCand,
    passesNearShopAtIso: "2026-12-21T10:00:00Z",
  };

  const resCairo = pickRunner(
    [cand],
    "sender",
    "2026-12-21T09:00:00Z",
    "Africa/Cairo",
  );
  assert(resCairo !== null);
  assert(resCairo.why.includes("12:00"));

  const resRiyadh = pickRunner(
    [cand],
    "sender",
    "2026-12-21T09:00:00Z",
    "Asia/Riyadh",
  );
  assert(resRiyadh !== null);
  assert(resRiyadh.why.includes("13:00"));
});

Deno.test("why never contains 'رفض'", () => {
  const cands: RunnerCandidate[] = [
    { ...baseCand, userId: "u1", openErrands: 1, declinedSameItem30d: 5 },
    { ...baseCand, userId: "u2", openErrands: 2, declinedSameItem30d: 0 },
  ];
  const res = pickRunner(cands, "sender", nowIso);
  assert(res !== null);
  assert(!res.why.includes("رفض"));
});

Deno.test("null alias falls back to 'فرد من العيلة'", () => {
  const cand: RunnerCandidate = { ...baseCand, alias: null };
  const res = pickRunner([cand], "sender", nowIso);
  assert(res !== null);
  assert(res.why.includes("فرد من العيلة"));
});

Deno.test("tie by input order", () => {
  const cands: RunnerCandidate[] = [
    { ...baseCand, userId: "u1", alias: "الأول" },
    { ...baseCand, userId: "u2", alias: "الثاني" },
  ];
  const res = pickRunner(cands, "sender", nowIso);
  assert(res !== null);
  assertEquals(res.userId, "u1");
});

Deno.test("pickRunner: the domain holder wins a tie and the why cites the responsibility", () => {
  const cands = [
    { ...baseCand, userId: "u1", alias: "سارة", openErrands: 0 },
    { ...baseCand, userId: "u2", alias: "عمر", openErrands: 1, holdsDomain: true },
  ];
  const res = pickRunner(cands, "sender", nowIso)!;
  assertEquals(res.userId, "u2");
  assertEquals(res.why, "المشتريات دي مسؤولية عمر في البيت");
  // a minor holding the domain is still never picked
  assertEquals(pickRunner([{ ...cands[1], isMinor: true }], "sender", nowIso), null);
});

Deno.test("outcome: 4/4 done wins a tie and the why says so; under 3 offered gives no line", () => {
  const o = (offered: number, done: number) => ({ offered, accepted: done, done, medianMinutesToDone: null });
  const a = { ...baseCand, userId: "a", alias: "علي" };
  const b = { ...baseCand, userId: "b", alias: "سارة", outcome: o(4, 4) };
  const r = pickRunner([a, b], "sender", nowIso)!;
  assertEquals(r.userId, "b");
  assert(r.why.includes("خلّص 4 من 4"), r.why);
  const few = pickRunner([a, { ...b, outcome: o(2, 2) }], "sender", nowIso)!;
  assertEquals(few.userId, "a");
  assert(!few.why.includes("خلّص"), few.why);
});
