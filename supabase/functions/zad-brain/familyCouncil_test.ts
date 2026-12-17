import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { executeTool, runTool } from "./index.ts";
import {
  defaultCouncilWeights,
  isMinorCouncilMember,
  isProtectedCouncilDomain,
} from "./familyCouncil.ts";
import { freshContext, MUTATING_TOOLS, validateFamilyCouncil } from "./validators.ts";

type Row = Record<string, unknown>;

const FAM_A = "fam-council-a";
const FAM_B = "fam-council-b";
const DAD = "11111111-1111-4111-8111-111111111111";
const MOM = "22222222-2222-4222-8222-222222222222";
const BRO = "33333333-3333-4333-8333-333333333333";
const KID = "44444444-4444-4444-8444-444444444444";
const OUTSIDER = "55555555-5555-4555-8555-555555555555";
const SCOPE = { source: "app_chat", runId: "council-run-1" } as const;

function fakeCouncilDb() {
  const tables: Record<string, Row[]> = {
    family_members: [
      { id: "fm-dad", family_id: FAM_A, is_home: true, user_id: DAD, role: "admin", alias: "ميرو", member_kind: "adult", birth_year: 1986 },
      { id: "fm-mom", family_id: FAM_A, is_home: true, user_id: MOM, role: "member", alias: "موني", member_kind: "adult", birth_year: 1960 },
      { id: "fm-bro", family_id: FAM_A, is_home: true, user_id: BRO, role: "member", alias: "كريم", member_kind: "adult", birth_year: 1994 },
      { id: "fm-kid", family_id: FAM_A, is_home: true, user_id: KID, role: "child", alias: "يوسف", member_kind: "child", birth_year: 2016 },
      { id: "fm-out", family_id: FAM_B, is_home: true, user_id: OUTSIDER, role: "admin", alias: "غريب", member_kind: "adult", birth_year: 1988 },
    ],
    zad_family_council_sessions: [],
    zad_family_council_votes: [],
    agent_actions: [],
    zad_guard_events: [],
  };

  const from = (table: string) => {
    const filters: Array<(r: Row) => boolean> = [];
    let single = false;
    let pending: Row[] | null = null;
    const b: any = {
      select: () => b,
      eq: (c: string, v: unknown) => (filters.push((r) => r[c] === v), b),
      maybeSingle: () => (single = true, b),
      single: () => (single = true, b),
      insert: (row: Row | Row[]) => {
        const list = (Array.isArray(row) ? row : [row]).map((r) => ({
          id: crypto.randomUUID(),
          created_at: new Date().toISOString(),
          ...r,
        }));
        (tables[table] ??= []).push(...list);
        pending = list;
        return b;
      },
      upsert: (row: Row, opts?: { onConflict?: string }) => {
        const tbl = (tables[table] ??= []);
        const keys = (opts?.onConflict ?? "").split(",").map((k) => k.trim()).filter(Boolean);
        const existing = keys.length
          ? tbl.find((r) => keys.every((k) => r[k] === row[k]))
          : undefined;
        if (existing) {
          Object.assign(existing, row);
          pending = [existing];
        } else {
          const created = { id: crypto.randomUUID(), created_at: new Date().toISOString(), ...row };
          tbl.push(created);
          pending = [created];
        }
        return b;
      },
      update: (patch: Row) => {
        b.then = (ok: (v: unknown) => unknown) => {
          const hit = (tables[table] ?? []).filter((r) => filters.every((f) => f(r)));
          for (const r of hit) Object.assign(r, patch);
          return Promise.resolve({ data: single ? hit[0] ?? null : hit, error: null }).then(ok);
        };
        return b;
      },
      then: (ok: (v: unknown) => unknown) => {
        const rows = pending ?? (tables[table] ?? []).filter((r) => filters.every((f) => f(r)));
        return Promise.resolve({ data: single ? rows[0] ?? null : rows, error: null }).then(ok);
      },
    };
    return b;
  };

  const rpc = (fn: string, args: Row) => {
    if (fn === "zad_is_minor_user") return Promise.resolve({ data: args.p_who === KID, error: null });
    return Promise.resolve({ data: null, error: null });
  };

  return { sb: { from, rpc } as any, tables };
}

Deno.test("familyCouncil helpers: protected domains, minor detection, and caregiver weights", () => {
  assertEquals(isProtectedCouncilDomain("financial"), true);
  assertEquals(isProtectedCouncilDomain("money"), true);
  assertEquals(isProtectedCouncilDomain("medical"), true);
  assertEquals(isProtectedCouncilDomain("general"), false);
  assertEquals(isProtectedCouncilDomain("schedule"), false);

  assertEquals(isMinorCouncilMember({ role: "child", member_kind: "child", birth_year: 2016 }, 2026), true);
  assertEquals(isMinorCouncilMember({ role: "member", member_kind: "adult", birth_year: 2012 }, 2026), true);
  assertEquals(isMinorCouncilMember({ role: "admin", member_kind: "adult", birth_year: 1986 }, 2026), false);

  const members = [
    { user_id: DAD, role: "admin", alias: "ميرو", member_kind: "adult", birth_year: 1986 },
    { user_id: MOM, role: "member", alias: "موني", member_kind: "adult", birth_year: 1960 },
    { user_id: KID, role: "child", alias: "يوسف", member_kind: "child", birth_year: 2016 },
  ];
  assertEquals(defaultCouncilWeights(members, "financial", 2026), { [DAD]: 2, [MOM]: 1, [KID]: 0.5 });
  assertEquals(defaultCouncilWeights(members, "general", 2026), { [DAD]: 1.5, [MOM]: 1, [KID]: 1 });
});

Deno.test("family_council validator enforces action, topic, options, and score bounds", async () => {
  assert(MUTATING_TOOLS.includes("family_council"));
  assertEquals((await validateFamilyCouncil({ action: "open", topic: "خطة المصيف", options: ["الساحل", "مطروح"] }, {}, freshContext(DAD))).ok, true);
  assertEquals((await validateFamilyCouncil({ action: "open", topic: "خ", options: ["أ", "ب"] }, {}, freshContext(DAD))).ok, false);
  assertEquals((await validateFamilyCouncil({ action: "open", topic: "خطة", options: ["واحد فقط"] }, {}, freshContext(DAD))).ok, false);
  assertEquals((await validateFamilyCouncil({ action: "vote", session_id: "s1", option: "أ", score: 1.5 }, {}, freshContext(DAD))).ok, false);
  assertEquals((await validateFamilyCouncil({ action: "vote", session_id: "s1", option: "أ", score: 0.5 }, {}, freshContext(DAD))).ok, true);
  assertEquals((await validateFamilyCouncil({ action: "resolve" }, {}, freshContext(DAD))).ok, false);
  assertEquals((await validateFamilyCouncil({ action: "resolve", session_id: "s1" }, {}, freshContext(DAD))).ok, true);
});

Deno.test("family_council: 4-member financial session blocks minor veto and resolves with caregiver weight", async () => {
  const { sb, tables } = fakeCouncilDb();

  // 1. Dad opens a financial council session
  const openRes = JSON.parse(await runTool(sb, DAD, "family_council", {
    action: "open",
    topic: "تقسيط تجديد المطبخ",
    domain: "financial",
    options: ["تقسيط ٦ شهور", "ادخار أولاً"],
  }, {}, freshContext(DAD), SCOPE));
  assertEquals(openRes.ok, true);
  assertEquals(openRes.status, "open");
  const sessionId = openRes.session_id as string;

  // 2. Child (Youssef) tries to veto on financial topic -> MUST BE REFUSED
  const kidVeto = await runTool(sb, KID, "family_council", {
    action: "vote",
    session_id: sessionId,
    option: "تقسيط ٦ شهور",
    score: -1,
    veto: true,
  }, {}, freshContext(KID), SCOPE);
  assertStringIncludes(kidVeto, "مرفوض:");
  assertEquals(tables.zad_family_council_votes.length, 0);

  // 3. Child votes with score (no veto), Mom/Kareem/Dad vote
  const kidVote = JSON.parse(await runTool(sb, KID, "family_council", {
    action: "vote",
    session_id: sessionId,
    option: "تقسيط ٦ شهور",
    score: -0.8,
    veto: false,
  }, {}, freshContext(KID), SCOPE));
  assertEquals(kidVote.ok, true);

  await runTool(sb, DAD, "family_council", { action: "vote", session_id: sessionId, option: "تقسيط ٦ شهور", score: 0.9, veto: false }, {}, freshContext(DAD), SCOPE);
  await runTool(sb, MOM, "family_council", { action: "vote", session_id: sessionId, option: "تقسيط ٦ شهور", score: 0.5, veto: false }, {}, freshContext(MOM), SCOPE);
  await runTool(sb, BRO, "family_council", { action: "vote", session_id: sessionId, option: "ادخار أولاً", score: 0.7, veto: false }, {}, freshContext(BRO), SCOPE);
  await runTool(sb, DAD, "family_council", { action: "vote", session_id: sessionId, option: "ادخار أولاً", score: 0.1, veto: false }, {}, freshContext(DAD), SCOPE);

  // 4. Child cannot resolve a financial session
  const kidResolve = await runTool(sb, KID, "family_council", { action: "resolve", session_id: sessionId }, {}, freshContext(KID), SCOPE);
  assertStringIncludes(kidResolve, "مرفوض:");

  // 5. Dad resolves: weights = {DAD: 2, MOM: 1, BRO: 1, KID: 0.5}
  //    Option "تقسيط ٦ شهور": 2*0.9 + 1*0.5 + 0.5*(-0.8) = 1.8 + 0.5 - 0.4 = 1.9
  //    Option "ادخار أولاً":   2*0.1 + 1*0.7 = 0.9
  const resolved = JSON.parse(await runTool(sb, DAD, "family_council", { action: "resolve", session_id: sessionId }, {}, freshContext(DAD), SCOPE));
  assertEquals(resolved.ok, true);
  assertEquals(resolved.verdict.option, "تقسيط ٦ شهور");
  assertEquals(resolved.verdict.total, 1.9);
  assertEquals(resolved.verdict.unhappy, [KID]);
  assertEquals(resolved.weights[DAD], 2);
  assertEquals(resolved.weights[KID], 0.5);

  // 6. Voting after resolution is rejected
  const lateVote = await executeTool(sb, MOM, "family_council", {
    action: "vote",
    session_id: sessionId,
    option: "ادخار أولاً",
    score: 1,
  }, {}, freshContext(MOM), SCOPE);
  assertStringIncludes(lateVote, "مرفوض:");
});

Deno.test("family_council: general session allows minor veto and enforces cross-family isolation", async () => {
  const { sb, tables } = fakeCouncilDb();

  const openRes = JSON.parse(await executeTool(sb, DAD, "family_council", {
    action: "open",
    topic: "فيلم الجمعة",
    domain: "general",
    options: ["كوميدي", "رعب"],
  }, {}, freshContext(DAD), SCOPE));
  const sessionId = openRes.session_id as string;

  // Outsider from FAM_B is blocked
  const outsiderVote = await executeTool(sb, OUTSIDER, "family_council", {
    action: "vote",
    session_id: sessionId,
    option: "رعب",
    score: 1,
  }, {}, freshContext(OUTSIDER), SCOPE);
  assertStringIncludes(outsiderVote, "مرفوض:");

  // Minor CAN veto on general topic ("رعب")
  const kidVeto = JSON.parse(await executeTool(sb, KID, "family_council", {
    action: "vote",
    session_id: sessionId,
    option: "رعب",
    score: -1,
    veto: true,
  }, {}, freshContext(KID), SCOPE));
  assertEquals(kidVeto.veto, true);

  await executeTool(sb, DAD, "family_council", { action: "vote", session_id: sessionId, option: "رعب", score: 1, veto: false }, {}, freshContext(DAD), SCOPE);
  await executeTool(sb, DAD, "family_council", { action: "vote", session_id: sessionId, option: "كوميدي", score: 0.4, veto: false }, {}, freshContext(DAD), SCOPE);
  await executeTool(sb, MOM, "family_council", { action: "vote", session_id: sessionId, option: "كوميدي", score: 0.8, veto: false }, {}, freshContext(MOM), SCOPE);

  const resolved = JSON.parse(await executeTool(sb, DAD, "family_council", {
    action: "resolve",
    session_id: sessionId,
  }, {}, freshContext(DAD), SCOPE));
  assertEquals(resolved.verdict.option, "كوميدي");
  assert(tables.zad_family_council_sessions[0].status === "resolved");
});

Deno.test("family_council: resolve strips any pre-existing minor veto row on medical session (defense-in-depth)", async () => {
  const { sb, tables } = fakeCouncilDb();
  const sessionId = "sess-med-1";
  tables.zad_family_council_sessions.push({
    id: sessionId,
    family_id: FAM_A,
    created_by: DAD,
    topic: "تطعيم المدرسة",
    domain: "medical",
    options: ["التطعيم الآن", "التأجيل"],
    status: "open",
    verdict: null,
  });
  tables.zad_family_council_votes.push(
    { id: "v1", session_id: sessionId, family_id: FAM_A, voter_id: KID, option: "التطعيم الآن", score: -1, veto: true },
    { id: "v2", session_id: sessionId, family_id: FAM_A, voter_id: DAD, option: "التطعيم الآن", score: 1, veto: false },
    { id: "v3", session_id: sessionId, family_id: FAM_A, voter_id: MOM, option: "التأجيل", score: 0.2, veto: false },
  );

  const resolved = JSON.parse(await executeTool(sb, DAD, "family_council", {
    action: "resolve",
    session_id: sessionId,
  }, {}, freshContext(DAD), SCOPE));
  assertEquals(resolved.verdict.option, "التطعيم الآن");
  // Dad (weight 2 * 1) + Kid (weight 0.5 * -1) = 1.5
  assertEquals(resolved.verdict.total, 1.5);
});
