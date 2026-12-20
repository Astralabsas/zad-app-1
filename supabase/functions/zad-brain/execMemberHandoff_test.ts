// 8.1 — «فكّر أحمد بالدرس الساعة ٥»: القرار، التسجيل، والتوصيل مرة واحدة في ساعات صاحبه.
import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import type { AgentHandoffRecord, MeshMember } from "../_shared/familyAgentMesh.ts";
import { CHAT_TOOLS } from "./chatTools.ts";
import {
  type AlarmAnswerPort, type AlarmAskRow, appointmentBindOffer, deliverDueHandoffs, execAnswerMemberAlarm, type DueHandoff, execRemindMember, type HandoffDeliveryPort, type HandoffPort, HANDOFF_STALE_MS,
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

// ── 8.4: منبه لفرد تاني بموافقته ──
async function withFlags<T>(mesh: string, alarm: string, run: () => Promise<T> | T): Promise<T> {
  const before = Deno.env.get("ZAD_NATIVE_ALARM");
  Deno.env.set("ZAD_NATIVE_ALARM", alarm);
  try { return await withMesh(mesh, run); } finally { before === undefined ? Deno.env.delete("ZAD_NATIVE_ALARM") : Deno.env.set("ZAD_NATIVE_ALARM", before); }
}
const wake = "2026-12-20T07:00:00+02:00"; // 05:00Z

Deno.test("alarm request: recorded only with both flags and a time; otherwise refused and nothing written", async () => {
  for (const [mesh, alarm, withAt, ok] of [["1", "1", true, true], ["1", "0", true, false], ["0", "1", true, false], ["0", "0", true, false], ["1", "1", false, false]] as const) {
    await withFlags(mesh, alarm, async () => {
      const { p, rows } = port();
      const r = await execRemindMember("u-mama", { to: "أحمد", text: "صحّيه ٧ الصبح", ...(withAt ? { at: wake } : {}) }, p, NOW);
      assertEquals(r.startsWith("scheduled"), ok, `${mesh}${alarm}${withAt}: ${r}`);
      assertEquals(rows.length, ok ? 1 : 0);
      if (ok) {
        assertEquals(rows[0].handoff_kind, "alarm_request");
        assertEquals(rows[0].payload.deliver_at, new Date(NOW).toISOString());
        assertStringIncludes(r, "موافقته");
      }
    });
  }
});

Deno.test("alarm request for a later day: asked within a day of it, because the phone's alarm has no date", () => withFlags("1", "1", async () => {
  const { p, rows } = port();
  const at = NOW + 3 * 86_400_000;
  const r = await execRemindMember("u-mama", { to: "أحمد", text: "صحّيه ٧ الصبح", at: new Date(at).toISOString() }, p, NOW);
  assertStringIncludes(r, "٢٠ ساعة");
  const ask = Date.parse(String(rows[0].payload.deliver_at));
  assert(ask < at && at - ask < 86_400_000);
}));

Deno.test("alarm request: a minor still cannot request one from an adult", () => withFlags("1", "1", async () => {
  const { p, rows } = port({ sender: kid, members: [kid, mama] });
  assertStringIncludes(await execRemindMember("u-kid", { to: "ماما", text: "صحيني ٧", at: wake }, p, NOW), "قاصر");
  assertEquals(rows.length, 0);
}));

Deno.test("alarm delivery: asked now as a question, never the hour before; an alarm in the past expires", () => withFlags("1", "1", async () => {
  const row = due({ handoff_kind: "alarm_request", payload: { message: "صحّيه", deliver_at: "2026-12-19T09:00:00Z", scheduled_at: "2026-12-20T05:00:00Z" } });
  const d = delivery([row]);
  assertEquals((await deliverDueHandoffs(d.p, NOW)).delivered, 1);
  assertStringIncludes(d.sent[0][2], "نعم أو لأ");
  assertEquals(d.sent[0][0], "u-ahmed");
  const old = delivery([{ ...row, payload: { ...row.payload, scheduled_at: "2026-12-19T09:30:00Z" } }]);
  assertEquals((await deliverDueHandoffs(old.p, NOW)).expired, 1);
  assertEquals(old.sent.length, 0);
}));

function answers(init: Partial<AlarmAskRow> & { to?: string } = {}) {
  const row = { id: "h1", status: "delivered", payload: { message: "صحّيه", scheduled_at: "2026-12-20T05:00:00Z" }, ...init };
  const owner = init.to ?? "u-ahmed";
  const p: AlarmAnswerPort = {
    get: async (id, u) => (id === row.id && u === owner ? row : null),
    settle: async (id, u, from, to) => { if (id !== row.id || u !== owner || row.status !== from) return false; row.status = to; return true; },
  };
  const calls: Array<{ hour: number; minute: number; label: string }> = [];
  const set = async (a: { hour: number; minute: number; label: string }) => { calls.push(a); return JSON.stringify({ status: "sent", devices: 1 }); };
  return { row, p, calls, set };
}
const tomorrow = Date.parse("2026-12-19T20:00:00Z");

Deno.test("alarm answer: yes sets it once on the recipient's own clock; a second yes does nothing", () => withFlags("1", "1", async () => {
  const a = answers();
  const r = await execAnswerMemberAlarm("u-ahmed", { id: "h1", accept: true }, a.p, "Africa/Cairo", a.set, tomorrow);
  assert(r.startsWith("{"), r);
  assertEquals(a.calls, [{ hour: 7, minute: 0, label: "صحّيه" }]);
  assertEquals(a.row.status, "accepted");
  assertStringIncludes(await execAnswerMemberAlarm("u-ahmed", { id: "h1", accept: true }, a.p, "Africa/Cairo", a.set, tomorrow), "اتقفل");
  assertEquals(a.calls.length, 1);
}));

Deno.test("alarm answer: no declines and sets nothing; a different member cannot answer", () => withFlags("1", "1", async () => {
  const a = answers();
  assertStringIncludes(await execAnswerMemberAlarm("u-mama", { id: "h1", accept: true }, a.p, "Africa/Cairo", a.set, tomorrow), "مفيش طلب");
  assertStringIncludes(await execAnswerMemberAlarm("u-ali", { id: "h1", accept: false }, a.p, "Africa/Cairo", a.set, tomorrow), "مفيش طلب");
  assertEquals(a.row.status, "delivered");
  await execAnswerMemberAlarm("u-ahmed", { id: "h1", accept: false }, a.p, "Africa/Cairo", a.set, tomorrow);
  assertEquals(a.row.status, "declined");
  assertEquals(a.calls.length, 0);
}));

Deno.test("alarm answer: a request whose time passed expires and is never set; a failed send reopens it; flags off refuse", async () => {
  await withFlags("1", "1", async () => {
    const a = answers();
    assertStringIncludes(await execAnswerMemberAlarm("u-ahmed", { id: "h1", accept: true }, a.p, "Africa/Cairo", a.set, Date.parse("2026-12-20T05:00:01Z")), "عدّى");
    assertEquals(a.row.status, "expired");
    assertEquals(a.calls.length, 0);
    const f = answers();
    const bad = async () => JSON.stringify({ status: "fallback_to_inapp_reminder" });
    assertStringIncludes(await execAnswerMemberAlarm("u-ahmed", { id: "h1", accept: true }, f.p, "Africa/Cairo", bad, tomorrow), "ماتظبطش");
    assertEquals(f.row.status, "delivered");
  });
  await withFlags("1", "0", async () => {
    const a = answers();
    assertStringIncludes(await execAnswerMemberAlarm("u-ahmed", { id: "h1", accept: true }, a.p, "Africa/Cairo", a.set, tomorrow), "مرفوض");
    assertEquals(a.row.status, "delivered");
  });
});

Deno.test("alarm answer: wired (tool offered only with both flags, validator, mutating, hint)", async () => {
  assert(CHAT_TOOLS.some((t) => t.name === "answer_member_alarm"));
  assert(MUTATING_TOOLS.includes("answer_member_alarm"));
  assertEquals((await validateTool("answer_member_alarm", { id: "x" }, null, freshContext("u"))).ok, false);
  const offered = () => scopeToolsForSpecialist(CHAT_TOOLS, "family").some((t) => t.name === "answer_member_alarm");
  await withFlags("1", "1", () => {
    assert(offered());
    assert(intentToolHints("اظبط منبه لأحمد ٧ الصبح").includes("remind_member"));
    assertEquals(intentToolHints("ظبطلي منبه ٧").includes("remind_member"), false);
  });
  await withFlags("1", "0", () => assertEquals(offered(), false));
  await withFlags("0", "1", () => assertEquals(offered(), false));
});

// ── 8.1: سؤال الربط بعد ميعاد لفرد تاني ──
Deno.test("bind offer: one question for another member's appointment, none for own, ambiguous or flag off", async () => {
  const { p } = port({ members: [mama, ahmed, ali, ali2] });
  await withMesh("1", async () => {
    const q = await appointmentBindOffer("u-mama", "أحمد", { title: "درس", timeLabel: "الخميس ٥" }, p);
    assertStringIncludes(q, "أحمد عنده درس");
    assertEquals(q.split("؟").length, 2); // سؤال واحد بس
    assertEquals(await appointmentBindOffer("u-mama", null, { title: "بنك" }, p), "");
    assertEquals(await appointmentBindOffer("u-mama", "ماما", { title: "بنك" }, p), "");
    assertEquals(await appointmentBindOffer("u-mama", "علي", { title: "x" }, p), "");
    assertEquals(await appointmentBindOffer("u-mama", "خالد", { title: "x" }, p), "");
  });
  await withMesh("0", async () => assertEquals(await appointmentBindOffer("u-mama", "أحمد", { title: "درس" }, p), ""));
});

Deno.test("remind_member intent: wider Egyptian and Gulf phrasings in, ordinary sentences out", () => withMesh("1", () => {
  for (const m of [
    "نبهي على سارة إن عندها درس الساعة ٥", "يا دادة ابقي فكري أحمد يكلم صاحبه بالليل", "ذكري أحمد يمر الصيدلية وهو راجع من الدوام",
    "نبهي نورة تشحن جوالها قبل لا تنام", "قولي لماما متنساش الدوا بتاع الساعة ٦", "قولي لماما لا تنسى مفاتيحها قبل تطلع",
    "فكّر أحمد بالدرس الساعة ٥", "قول لأحمد يفتكر الدرس",
  ]) assert(intentToolHints(m).includes("remind_member"), m);
  for (const m of ["فكرني بالدوا", "بفكر اشتري عربية", "ذكرى جوازنا امتى", "فكرني أشتري لبن الصبح", "خلّيني أعمل طلبية من مطعم الفلافل", "فكر في الموضوع"]) {
    assertEquals(intentToolHints(m).includes("remind_member"), false, m);
  }
}));
