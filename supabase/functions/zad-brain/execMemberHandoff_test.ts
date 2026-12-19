// 8.1 — «فكّر أحمد بالدرس الساعة ٥»: القرار، التسجيل، والتوصيل مرة واحدة في ساعات صاحبه.
import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import type { AgentHandoffRecord, MeshMember } from "../_shared/familyAgentMesh.ts";
import { CHAT_TOOLS } from "./chatTools.ts";
import {
  deliverDueHandoffs, type DueHandoff, execRemindMember, type HandoffDeliveryPort, type HandoffPort, HANDOFF_STALE_MS,
} from "./execMemberHandoff.ts";
import { intentToolHints, scopeToolsForSpecialist } from "./specialists.ts";
import { freshContext, MUTATING_TOOLS, validateTool } from "./validators.ts";

const NOW = Date.parse("2026-12-19T10:00:00Z");
const mk = (userId: string, alias: string, role: string, extra: Partial<MeshMember> = {}): MeshMember =>
  ({ userId, memberId: `m-${userId}`, alias, role, chatId: null, familyId: "fam", ...extra });
const mama = mk("u-mama", "ماما", "admin");
const ahmed = mk("u-ahmed", "أحمد", "child", { memberKind: "child" });
const ali = mk("u-ali", "علي", "member");
const ali2 = mk("u-ali2", "علي", "member");
const kid = mk("u-kid", "يوسف", "child", { memberKind: "child" });

function port(o: { sender?: MeshMember; members?: MeshMember[]; insertErr?: string | null; none?: boolean } = {}) {
  const rows: AgentHandoffRecord[] = [];
  const p: HandoffPort = {
    household: async () => o.none ? null : { sender: o.sender ?? mama, members: o.members ?? [mama, ahmed, ali] },
    insert: async (r) => { rows.push(r); return o.insertErr ?? null; },
  };
  return { p, rows };
}
async function withMesh<T>(value: string, run: () => Promise<T> | T): Promise<T> {
  const before = Deno.env.get("ZAD_FAMILY_MESH");
  Deno.env.set("ZAD_FAMILY_MESH", value);
  try { return await run(); } finally { before === undefined ? Deno.env.delete("ZAD_FAMILY_MESH") : Deno.env.set("ZAD_FAMILY_MESH", before); }
}
const at = "2026-12-19T17:00:00+02:00";

Deno.test("happy path: a pending reminder row, due an hour before, never claims delivery", () => withMesh("1", async () => {
  const { p, rows } = port();
  const r = await execRemindMember("u-mama", { to: "أحمد", text: "الدرس الساعة ٥", at }, p, NOW);
  assert(r.startsWith("scheduled"), r);
  assertStringIncludes(r, "لسه ماوصلش");
  assertEquals(rows.length, 1);
  assertEquals(rows[0].to_user_id, "u-ahmed");
  assertEquals(rows[0].from_user_id, "u-mama");
  assertEquals(rows[0].status, "pending");
  assertEquals(rows[0].handoff_kind, "reminder");
  assertEquals(rows[0].payload.deliver_at, "2026-12-19T14:00:00.000Z");
}));

Deno.test("flag off: refused and nothing written", () => withMesh("0", async () => {
  const { p, rows } = port();
  assertStringIncludes(await execRemindMember("u-mama", { to: "أحمد", text: "x", at }, p, NOW), "مرفوض");
  assertEquals(rows.length, 0);
}));

Deno.test("ambiguous and unknown names never guess", () => withMesh("1", async () => {
  const a = port({ members: [mama, ali, ali2] });
  assert((await execRemindMember("u-mama", { to: "علي", text: "x" }, a.p, NOW)).startsWith("ambiguous"));
  assert((await execRemindMember("u-mama", { to: "خالد", text: "x" }, a.p, NOW)).startsWith("no_partner"));
  assertEquals(a.rows.length, 0);
  assertStringIncludes(await execRemindMember("u-mama", { to: "أحمد", text: "x" }, port({ none: true }).p, NOW), "مش في عيلة");
}));

Deno.test("a minor cannot hand an adult money, health or an alarm", () => withMesh("1", async () => {
  const { p, rows } = port({ sender: kid, members: [kid, mama, ahmed] });
  for (const text of ["ادفعي الفلوس بكرة", "خدي الدوا", "صحيني الساعة ٧"]) {
    const r = await execRemindMember("u-kid", { to: "ماما", text }, p, NOW);
    assertStringIncludes(r, "قاصر");
  }
  assertEquals(rows.length, 0);
  assert((await execRemindMember("u-kid", { to: "ماما", text: "عندي مدرسة بدري" }, p, NOW)).startsWith("scheduled"));
}));

Deno.test("only a wake-up order is an alarm: health insurance and a soon event are reminders", () => withMesh("1", async () => {
  const { p, rows } = port();
  assertStringIncludes(await execRemindMember("u-mama", { to: "أحمد", text: "صحّيه ٧ الصبح" }, p, NOW), "منبه");
  for (const text of ["ورق التأمين الصحي", "كشف صحي", "الحل الصحيح"]) {
    assert((await execRemindMember("u-mama", { to: "أحمد", text }, p, NOW)).startsWith("scheduled"), text);
  }
  const soon = await execRemindMember("u-mama", { to: "أحمد", text: "الدرس", at: new Date(NOW + 20 * 60_000).toISOString() }, p, NOW);
  assertStringIncludes(soon, "خلال دقايق");
  assertEquals(rows.at(-1)!.payload.deliver_at, new Date(NOW).toISOString());
}));

Deno.test("hurtful text is held for a calmer wording; as_is overrides; surprise for the recipient is refused", () => withMesh("1", async () => {
  const { p, rows } = port();
  const r = await execRemindMember("u-mama", { to: "أحمد", text: "انت غبي ومبتفهمش، ذاكر" }, p, NOW);
  assert(r.startsWith("calmer"), r);
  assertEquals(rows.length, 0);
  assert((await execRemindMember("u-mama", { to: "أحمد", text: "انت غبي ومبتفهمش، ذاكر", as_is: true }, p, NOW)).startsWith("scheduled"));
  assert((await execRemindMember("u-mama", { to: "أحمد", text: "مفاجأة لأحمد بكرة" }, p, NOW)).startsWith("surprise"));
}));

Deno.test("a failed insert is reported, not hidden", () => withMesh("1", async () => {
  const r = await execRemindMember("u-mama", { to: "أحمد", text: "x" }, port({ insertErr: "boom" }).p, NOW);
  assertStringIncludes(r, "مقدرتش");
  assert(!r.startsWith("scheduled"));
}));

Deno.test("someone from another household is never reachable", () => withMesh("1", async () => {
  const stranger = mk("u-far", "سارة", "admin", { familyId: "other" });
  const { p, rows } = port({ members: [mama, stranger] });
  const r = await execRemindMember("u-mama", { to: "سارة", text: "x" }, p, NOW);
  assert(!r.startsWith("scheduled"), r);
  assertEquals(rows.length, 0);
}));

// ── التوصيل ──
function delivery(rows: DueHandoff[], o: { quiet?: boolean; send?: "sent" | "held" | "none" | "throw" } = {}) {
  const state = new Map(rows.map((r) => [r.id, "pending"]));
  const sent: Array<[string, string, string]> = [];
  const p: HandoffDeliveryPort = {
    pending: async () => rows.filter((r) => state.get(r.id) === "pending"),
    claim: async (id) => { if (state.get(id) !== "pending") return false; state.set(id, "delivered"); return true; },
    release: async (id) => { if (state.get(id) === "delivered") state.set(id, "pending"); },
    expire: async (id) => { state.set(id, "expired"); },
    recipientClock: async () => ({ tz: "Africa/Cairo", quiet: () => o.quiet ?? false }),
    senderName: async () => "ماما",
    send: async (u, t, b) => { if (o.send === "throw") throw new Error("x"); sent.push([u, t, b]); return o.send ?? "sent"; },
  };
  return { p, state, sent };
}
const due = (over: Partial<DueHandoff> = {}): DueHandoff => ({
  id: "h1", from_user_id: "u-mama", to_user_id: "u-ahmed", created_at: "2026-12-19T08:00:00Z", respects_quiet_hours: true,
  payload: { message: "الدرس", deliver_at: "2026-12-19T09:00:00Z", scheduled_at: "2026-12-19T10:00:00Z" }, ...over,
});

Deno.test("delivery: sent to the recipient only; a second run sends nothing", async () => {
  const d = delivery([due()]);
  assertEquals((await deliverDueHandoffs(d.p, NOW)).delivered, 1);
  assertEquals((await deliverDueHandoffs(d.p, NOW)).delivered, 0);
  assertEquals(d.sent.map((x) => x.slice(0, 2)), [["u-ahmed", "تذكير من ماما"]]);
  // الميعاد بتوقيت المستلم (١٠ UTC = ١٢ القاهرة)، لأن التذكير بيوصل قبله بساعة.
  assert(/^الدرس \(الميعاد .*١٢:٠٠/.test(d.sent[0][2]), d.sent[0][2]);
  assertEquals(d.state.get("h1"), "delivered");
});

Deno.test("delivery: two concurrent runs, one claim wins", async () => {
  const d = delivery([due()]);
  const [a, b] = await Promise.all([deliverDueHandoffs(d.p, NOW), deliverDueHandoffs(d.p, NOW)]);
  assertEquals(a.delivered + b.delivered, 1);
  assertEquals(d.sent.length, 1);
});

Deno.test("delivery: the recipient's quiet hours defer it, still pending", async () => {
  const d = delivery([due()], { quiet: true });
  assertEquals((await deliverDueHandoffs(d.p, NOW)).deferred, 1);
  assertEquals(d.sent.length, 0);
  assertEquals(d.state.get("h1"), "pending");
});

Deno.test("delivery: not yet due waits; stale expires; nothing sent leaves it retryable", async () => {
  const early = delivery([due({ payload: { message: "x", deliver_at: "2026-12-19T12:00:00Z" } })]);
  assertEquals((await deliverDueHandoffs(early.p, NOW)).delivered, 0);
  const stale = delivery([due({ payload: { message: "x", deliver_at: "2026-12-18T08:00:00Z", scheduled_at: new Date(NOW - HANDOFF_STALE_MS - 1000).toISOString() } })]);
  assertEquals((await deliverDueHandoffs(stale.p, NOW)).expired, 1);
  assertEquals(stale.state.get("h1"), "expired");
  for (const send of ["none", "throw"] as const) {
    const d = delivery([due()], { send });
    assertEquals((await deliverDueHandoffs(d.p, NOW)).failed, 1);
    assertEquals(d.state.get("h1"), "pending");
  }
  const held = delivery([due()], { send: "held" });
  assertEquals((await deliverDueHandoffs(held.p, NOW)).delivered, 1);
  assertEquals(held.state.get("h1"), "delivered");
});

Deno.test("wired: offered and hinted only with the flag; validator; mutating", async () => {
  assert(CHAT_TOOLS.some((t) => t.name === "remind_member"));
  assert(MUTATING_TOOLS.includes("remind_member"));
  assert((await validateTool("remind_member", { to: "أحمد", text: "الدرس" }, null, freshContext("u"))).ok);
  assertEquals((await validateTool("remind_member", { to: "أحمد", text: "" }, null, freshContext("u"))).ok, false);
  const offered = () => scopeToolsForSpecialist(CHAT_TOOLS, "family").some((t) => t.name === "remind_member");
  await withMesh("1", () => {
    assert(intentToolHints("فكّر أحمد بالدرس الساعة ٥").includes("remind_member"));
    assertEquals(intentToolHints("فكرني بالدرس").includes("remind_member"), false);
    assert(offered());
  });
  await withMesh("0", () => {
    assertEquals(intentToolHints("فكّر أحمد بالدرس الساعة ٥").includes("remind_member"), false);
    assertEquals(offered(), false);
  });
});
