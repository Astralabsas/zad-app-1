import { assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import type { MeshMember } from "../_shared/familyAgentMesh.ts";
import type { FamilyScope } from "../_shared/familyScope.ts";
import { type AgentAskPort, type AskRow, execAnswerMemberAgent, execAskMemberAgent, supabaseAgentAskPort } from "./execAgentAsk.ts";

Deno.env.set("ZAD_FAMILY_MESH", "1");
const mem = (userId: string, alias: string, role: string, memberKind: MeshMember["memberKind"] = "parent"): MeshMember =>
  ({ userId, memberId: userId, alias, role, chatId: null, familyId: "f", memberKind, birthYear: null });
const MUM = mem("mum", "ماما", "member"), SON = mem("son", "عمر", "member", "child"), DAD = mem("dad", "أحمد", "member"), SARA = mem("s1", "سارة", "member"), SARA2 = mem("s2", "سارة", "member");

function port(opts: { from: MeshMember; members: MeshMember[]; can?: (id: string, d: string) => boolean; minor?: string[]; facts?: Record<string, string[]>; rows?: AskRow[]; quiet?: boolean }) {
  const log = { inserted: [] as Record<string, unknown>[], notes: [] as Array<[string, string]>, settled: [] as unknown[] };
  const p: AgentAskPort = {
    household: async () => ({ sender: { ...opts.from, familyId: "f" }, members: opts.members }),
    scope: async () => ({
      viewerId: opts.from.userId, familyId: "f", degraded: false,
      members: [opts.from, ...opts.members].map((m) => ({ id: m.userId, alias: m.alias ?? "", minor: (opts.minor ?? []).includes(m.userId), guardian: false, familyId: "f", consent: {} })),
      can: (id: string, d: string) => opts.can?.(id, d) ?? false,
    }) as unknown as FamilyScope,
    facts: async (owner) => (opts.facts?.[owner] ?? []).map((note) => ({ note, source: "جدولها", at: "2026-12-21T10:00:00Z" })),
    insert: async (r) => (log.inserted.push(r), null),
    get: async (id) => opts.rows?.find((r) => r.id === id) ?? null,
    settle: async (_i, _f, to, payload) => (log.settled.push([to, payload]), true),
    quiet: async () => opts.quiet === true,
    freeRows: async () => [],
    notify: async (u, _t, b) => { log.notes.push([u, b]); },
  };
  return { p, log };
}

Deno.test("ask: allowed + facts answers A at once, records done, never bothers B", async () => {
  const { p, log } = port({ from: DAD, members: [MUM], can: () => true, facts: { mum: ["دكتور ١٠ص"] } });
  const r = await execAskMemberAgent("dad", { to: "ماما", domain: "schedule", question: "مواعيدها بكرة" }, p);
  assertStringIncludes(r, "answer:");
  assertStringIncludes(r, "دكتور");
  assertEquals(log.inserted[0].status, "done");
  assertEquals(log.inserted[0].handoff_kind, "agent_ask");
  assertEquals(log.notes, []);
});

Deno.test("ask: not allowed -> B asked once, B's facts never reach A", async () => {
  const { p, log } = port({ from: DAD, members: [MUM], can: () => false, facts: { mum: ["سر ماما"] } });
  const r = await execAskMemberAgent("dad", { to: "ماما", domain: "memory", question: "ايه الجديد" }, p);
  assertStringIncludes(r, "asked:");
  assertEquals(r.includes("سر ماما"), false);
  assertEquals(log.inserted[0].status, "delivered");
  assertEquals(log.notes.length, 1);
  assertEquals(log.notes[0][0], "mum");
});

Deno.test("ask: allowed but no facts falls back to asking B", async () => {
  const { p, log } = port({ from: DAD, members: [MUM], can: () => true });
  assertStringIncludes(await execAskMemberAgent("dad", { to: "ماما", domain: "schedule", question: "x" }, p), "asked:");
  assertEquals(log.notes.length, 1);
});

Deno.test("ask: ambiguous target asks the user, writes nothing", async () => {
  const { p, log } = port({ from: DAD, members: [SARA, SARA2], can: () => true });
  const r = await execAskMemberAgent("dad", { to: "سارة", domain: "schedule", question: "x" }, p);
  assertStringIncludes(r, "ambiguous:");
  assertEquals(log.inserted, []);
});

Deno.test("ask: a minor cannot ask an adult for a domain not allowed; B is not bothered", async () => {
  const { p, log } = port({ from: SON, members: [MUM], minor: ["son"], can: () => false });
  const r = await execAskMemberAgent("son", { to: "ماما", domain: "medicines", question: "دواها ايه" }, p);
  assertStringIncludes(r, "مرفوض");
  assertEquals(log.inserted, []);
  assertEquals(log.notes, []);
});

const row = (over: Partial<AskRow> = {}): AskRow => ({ id: "h1", status: "delivered", from_user_id: "dad", family_id: "f", created_at: new Date().toISOString(), payload: { question: "q", domain: "schedule" }, ...over });

Deno.test("answer: allow answers from B's facts and relays to A", async () => {
  const { p, log } = port({ from: MUM, members: [DAD], facts: { mum: ["فاضية بعد ٥"] }, rows: [row()] });
  const r = await execAnswerMemberAgent("mum", { handoff_id: "h1", reply: "ايوه" }, p);
  assertStringIncludes(r, "done:");
  assertEquals(log.notes[0][0], "dad");
  assertStringIncludes(log.notes[0][1], "فاضية بعد ٥");
  assertEquals((log.settled[0] as [string])[0], "done");
});

Deno.test("answer: deny relays a decline with no facts; later stays pending; unclear re-asks", async () => {
  const { p, log } = port({ from: MUM, members: [DAD], facts: { mum: ["سر"] }, rows: [row()] });
  assertStringIncludes(await execAnswerMemberAgent("mum", { handoff_id: "h1", reply: "لا" }, p), "declined:");
  assertEquals(log.notes[0][1].includes("سر"), false);
  assertStringIncludes(await execAnswerMemberAgent("mum", { handoff_id: "h1", reply: "بعدين" }, p), "later:");
  assertStringIncludes(await execAnswerMemberAgent("mum", { handoff_id: "h1", reply: "هممم" }, p), "unclear:");
  assertEquals(log.settled.length, 1);
});

Deno.test("answer: someone else's ask, a closed ask, and an expired ask are all refused", async () => {
  const { p, log } = port({ from: MUM, members: [DAD], rows: [row(), row({ id: "h2", status: "done" }), row({ id: "h3", created_at: "2020-01-01T00:00:00Z" })] });
  assertStringIncludes(await execAnswerMemberAgent("mum", { handoff_id: "nope", reply: "ايوه" }, p), "مرفوض");
  assertStringIncludes(await execAnswerMemberAgent("mum", { handoff_id: "h2", reply: "ايوه" }, p), "اتقفل");
  assertStringIncludes(await execAnswerMemberAgent("mum", { handoff_id: "h3", reply: "ايوه" }, p), "انتهى");
  assertEquals((log.settled[0] as [string])[0], "expired");
  assertEquals(log.notes, []);
});

Deno.test("answer: a sensitive note of B never reaches A even on allow", async () => {
  const { p, log } = port({ from: MUM, members: [DAD], facts: { mum: ["عندها اكتئاب وبتاخد علاج نفسي"] }, rows: [row({ payload: { question: "q", domain: "memory" } })] });
  await execAnswerMemberAgent("mum", { handoff_id: "h1", reply: "ايوه" }, p);
  assertEquals(log.notes[0][1].includes("اكتئاب"), false);
  assertStringIncludes(log.notes[0][1], "معنديش");
});

Deno.test("ask: B in quiet hours -> row stays pending, no push now", async () => {
  const { p, log } = port({ from: DAD, members: [MUM], can: () => false, quiet: true });
  assertStringIncludes(await execAskMemberAgent("dad", { to: "ماما", domain: "memory", question: "x" }, p), "asked:");
  assertEquals(log.inserted[0].status, "pending");
  assertEquals(log.notes, []);
});

Deno.test("schedule facts come from appointmentFacts (Cairo wording, 3 max, private and surprise filtered)", async () => {
  const NOW = Date.parse("2026-12-19T10:00:00Z");
  const rows = [
    { title: "دكتور", kind: "medical", starts_at: "2026-12-20T12:00:00Z" },
    { title: "ميعاد خاص", kind: "private", starts_at: "2026-12-20T13:00:00Z" },
    { title: "مفاجأة عيد ميلاد", kind: "family", starts_at: "2026-12-20T14:00:00Z" },
  ];
  const q: any = { select: () => q, eq: () => q, gte: () => q, lte: () => q, order: () => q, limit: () => Promise.resolve({ data: rows, error: null }) };
  const facts = await supabaseAgentAskPort({ from: () => q } as any).facts("u", "f", "schedule", NOW);
  assertEquals(facts, [{ note: "دكتور يوم 20/12 الساعة 14:00", source: "مواعيده", at: "2026-12-20T12:00:00Z" }]);
});
