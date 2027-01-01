// 8.1 — «فكّر أحمد بالدرس الساعة ٥»: القرار، التسجيل، والتوصيل مرة واحدة في ساعات صاحبه.
import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import type { AgentHandoffRecord, MeshMember } from "../_shared/familyAgentMesh.ts";
import { CHAT_TOOLS } from "./chatTools.ts";
import {
  answerErrandCallback, type AlarmAnswerPort, type AlarmAskRow, appointmentBindOffer, deliverDueHandoffs, execAnswerMemberAlarm, execAnswerMemberRequest, type DueHandoff, execErrandDone, execErrandUnavailable, execRemindMember, expireStaleErrands, type ErrandExpiryPort, type OpenErrand, type HandoffDeliveryPort, type HandoffPort, HANDOFF_STALE_MS, type RequestAnswerPort, type RequestRow, openErrandFor, stockedItemIn,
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
  const errandIds: Array<string | undefined> = [];
  const p: HandoffDeliveryPort = {
    pending: async () => rows.filter((r) => state.get(r.id) === "pending"),
    claim: async (id) => { if (state.get(id) !== "pending") return false; state.set(id, "delivered"); return true; },
    release: async (id) => { if (state.get(id) === "delivered") state.set(id, "pending"); },
    expire: async (id) => { state.set(id, "expired"); },
    recipientClock: async () => ({ tz: "Africa/Cairo", quiet: () => o.quiet ?? false }),
    senderName: async () => "ماما",
    send: async (u, t, b, e) => { if (o.send === "throw") throw new Error("x"); sent.push([u, t, b]); errandIds.push(e); return o.send ?? "sent"; },
  };
  return { p, state, sent, errandIds };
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
  assert((await validateTool("remind_member", { text: "محتاجين لبن" }, null, freshContext("u"))).ok);
  const offered = () => scopeToolsForSpecialist(CHAT_TOOLS, "family").some((t) => t.name === "remind_member");
  await withMesh("1", () => {
    assert(intentToolHints("فكّر أحمد بالدرس الساعة ٥").includes("remind_member"));
    assertEquals(intentToolHints("فكرني بالدرس").includes("remind_member"), false);
    for (const ask of ["محتاجين لبن، حد يجيبه وهو راجع", "حد يجيب عيش", "هاتلنا رز وانت جاي", "ناقصنا سكر"]) {
      assert(intentToolHints(ask).includes("remind_member"), ask);
    }
    assertEquals(intentToolHints("المحتاجين في رمضان").includes("remind_member"), false);
    const names = (m: string) => scopeToolsForSpecialist(CHAT_TOOLS, "family", "pantry", intentToolHints(m), m).map((t) => t.name);
    assertEquals(names("محتاجين لبن، حد يجيبه وهو راجع").includes("add_shopping_item"), false);
    assert(names("محتاجين لبن، حد يجيبه وهو راجع").includes("remind_member"));
    assert(names("محتاجين لبن").includes("add_shopping_item"));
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

// ── Family Errand Tests ─────────────────────────────────────────────────────────────

Deno.test("errand detection for 'هات لبن وانت راجع' (kind errand), 'ادفع الفاتورة' stays financial, 'صحيني الساعة ٧' stays alarm", () => withMesh("1", async () => {
  const { p, rows } = port();
  const rErrand = await execRemindMember("u-mama", { to: "أحمد", text: "هات لبن وانت راجع" }, p, NOW);
  assert(rErrand.startsWith("scheduled"), rErrand);
  assertStringIncludes(rErrand, "اتبعت لـأحمد");
  assertStringIncludes(rErrand, "وهيرد بنعم أو لأ");
  assertEquals(rows.length, 1);
  assertEquals(rows[0].handoff_kind, "errand");

  const rFin = await execRemindMember("u-mama", { to: "أحمد", text: "ادفع الفاتورة" }, p, NOW);
  assert(rFin.startsWith("scheduled"), rFin);
  assertEquals(rows[1].handoff_kind, "reminder");
  assertEquals(rows[1].payload.domain, "financial");

  await withFlags("1", "1", async () => {
    const rAlarm = await execRemindMember("u-mama", { to: "أحمد", text: "صحيني الساعة ٧", at: wake }, p, NOW);
    assert(rAlarm.startsWith("scheduled"), rAlarm);
    assertEquals(rows[2].handoff_kind, "alarm_request");
  });
}));

Deno.test("an errand about money keeps the protected financial domain; 'خد دواك' is not an errand", () => withMesh("1", async () => {
  const { p, rows } = port();
  await execRemindMember("u-mama", { to: "أحمد", text: "روح ادفع القسط" }, p, NOW);
  assertEquals(rows[0].handoff_kind, "errand");
  assertEquals(rows[0].payload.domain, "financial");
  await execRemindMember("u-mama", { to: "أحمد", text: "خد دواك" }, p, NOW);
  assertEquals(rows[1].handoff_kind, "reminder");
  assertEquals(rows[1].payload.domain, "medical");
}));

Deno.test("delivery title and body for an errand row", async () => {
  const row = due({ handoff_kind: "errand", payload: { message: "هات لبن وانت راجع" } });
  const d = delivery([row]);
  assertEquals((await deliverDueHandoffs(d.p, NOW)).delivered, 1);
  assertEquals(d.sent.length, 1);
  assertEquals(d.sent[0][0], "u-ahmed");
  assertEquals(d.sent[0][1], "ماما محتاج منك حاجة");
  assertStringIncludes(d.sent[0][2], "هات لبن وانت راجع. رد على زاد: هتقدر؟");
});

function requestAnswers(init: Partial<RequestRow> & { to?: string; reroutedTo?: string } = {}) {
  const { reroutedTo, ...rest } = init;
  const row: RequestRow = { id: "req-1", status: "delivered", from_user_id: "u-mama", family_id: "fam", payload: { message: "هات لبن وانت راجع" }, ...rest };
  const owner = init.to ?? "u-ahmed";
  const notifications: Array<{ userId: string; title: string; body: string }> = [];
  // قواعد الرد والتحويل نفسها في قاعدة البيانات (errand_lifecycle_test.sql)؛ هنا بنحاكي نتيجتها بس.
  const p: RequestAnswerPort = {
    get: async (id, u) => (id === row.id && u === owner ? row : null),
    answer: async (id, u, accept) => {
      if (id !== row.id || u !== owner) return { ok: false, reason: "not_found" };
      if (row.status !== "delivered" && row.status !== "pending") return { ok: true, already: true, status: row.status };
      row.status = accept ? "accepted" : "declined";
      return { ok: true, status: row.status, ...(!accept && reroutedTo !== undefined ? { rerouted_to: reroutedTo } : {}) };
    },
    name: async (u) => u === "u-ahmed" ? "أحمد" : null,
    notify: async (userId, title, body) => { notifications.push({ userId, title, body }); },
  };
  return { row, p, notifications };
}

Deno.test("answer member request: accept -> accepted + sender notified with recipient name", () => withMesh("1", async () => {
  const a = requestAnswers();
  const r = await execAnswerMemberRequest("u-ahmed", { id: "req-1", accept: true }, a.p);
  assert(r.startsWith("accepted:"), r);
  assertEquals(a.row.status, "accepted");
  assertEquals(a.notifications.length, 1);
  assertEquals(a.notifications[0].userId, "u-mama");
  assertEquals(a.notifications[0].title, "أحمد وافق");
  assertEquals(a.notifications[0].body, "أحمد هيجيب هات لبن وانت راجع");
}));

Deno.test("answer member request: decline -> declined + sender notified", () => withMesh("1", async () => {
  const a = requestAnswers();
  const r = await execAnswerMemberRequest("u-ahmed", { id: "req-1", accept: false }, a.p);
  assert(r.startsWith("declined:"), r);
  assertEquals(a.row.status, "declined");
  assertEquals(a.notifications.length, 1);
  assertEquals(a.notifications[0].userId, "u-mama");
  assertEquals(a.notifications[0].title, "أحمد مش هيقدر");
  assertEquals(a.notifications[0].body, "أحمد مش هيقدر. تحب تطلبها من حد تاني؟");
}));

Deno.test("answer member request: wrong id, already closed, mesh off", async () => {
  await withMesh("1", async () => {
    const a = requestAnswers();
    assertStringIncludes(await execAnswerMemberRequest("u-ahmed", { id: "wrong", accept: true }, a.p), "مفيش طلب");
    assertStringIncludes(await execAnswerMemberRequest("u-ali", { id: "req-1", accept: true }, a.p), "مفيش طلب");

    // Close it first
    await execAnswerMemberRequest("u-ahmed", { id: "req-1", accept: true }, a.p);
    // Try again
    assertStringIncludes(await execAnswerMemberRequest("u-ahmed", { id: "req-1", accept: true }, a.p), "اتقفل قبل كده");
  });

  await withMesh("0", async () => {
    const a = requestAnswers();
    assertStringIncludes(await execAnswerMemberRequest("u-ahmed", { id: "req-1", accept: true }, a.p), "مرفوض");
  });
});

Deno.test("errand decline: the database's reroute is told to the sender; none -> ask about someone else", () => withMesh("1", async () => {
  const a = requestAnswers({ reroutedTo: "عمر" });
  const r = await execAnswerMemberRequest("u-ahmed", { id: "req-1", accept: false }, a.p);
  assertStringIncludes(r, "عمر");
  assertEquals(a.row.status, "declined");
  assertEquals(a.notifications.map((n) => [n.userId, n.body]), [["u-mama", "أحمد مش هيقدر، فبعتّها لـعمر"]]);
  const none = requestAnswers();
  assertStringIncludes(await execAnswerMemberRequest("u-ahmed", { id: "req-1", accept: false }, none.p), "مفيش حد تاني");
  assertStringIncludes(none.notifications[0].body, "تحب تطلبها من حد تاني");
}));

Deno.test("errand answer: a second answer (retry, double tap) notifies nobody", () => withMesh("1", async () => {
  const a = requestAnswers();
  await execAnswerMemberRequest("u-ahmed", { id: "req-1", accept: true }, a.p);
  a.row.status = "delivered"; // the row read before the race; the database already settled it
  const p2 = { ...a.p, answer: async () => ({ ok: true, already: true, status: "accepted" }) };
  assertEquals(await execAnswerMemberRequest("u-ahmed", { id: "req-1", accept: false }, p2), "الطلب ده اتقفل قبل كده.");
  assertEquals(a.notifications.length, 1);
}));

Deno.test("errand delivery attaches the keyboard id; reminder delivery does not", async () => {
  const d = delivery([due({ id: "e1", handoff_kind: "errand", payload: { message: "هات لبن", deliver_at: "2026-12-19T09:00:00Z" } }), due({ id: "r1" })]);
  await deliverDueHandoffs(d.p, NOW);
  assertEquals(d.errandIds, ["e1", undefined]);
});

Deno.test("errand in quiet hours stays pending (calmGate digest), never dropped", async () => {
  const d = delivery([due({ id: "e1", handoff_kind: "errand", respects_quiet_hours: true, payload: { message: "هات لبن", deliver_at: "2026-12-19T09:00:00Z" } })], { quiet: true });
  const r = await deliverDueHandoffs(d.p, NOW);
  assertEquals([r.deferred, r.delivered, d.state.get("e1")], [1, 0, "pending"]);
});

Deno.test("errand callback: right chat user answers; wrong user and malformed data do nothing", () => withMesh("1", async () => {
  const a = requestAnswers();
  assertEquals(await answerErrandCallback("zz:1", "u-ahmed", a.p), null);
  assertEquals(await answerErrandCallback("er:req-1:x", "u-ahmed", a.p), null);
  assertStringIncludes(String(await answerErrandCallback("er:req-1:a", "u-ali", a.p)), "مفيش طلب");
  assertEquals(a.row.status, "delivered");
  assertStringIncludes(String(await answerErrandCallback("er:req-1:a", "u-ahmed", a.p)), "هتعملها");
  assertEquals(a.row.status, "accepted");
}));

Deno.test("errand stock check: enough milk at home -> ask first, nothing sent; low stock or confirmed -> sent", () => withMesh("1", async () => {
  const withPantry = (rows: Array<{ item_name: string; quantity: number; low_stock_threshold?: number }> | null) => {
    const a = port({ members: [mama, ali] });
    return { ...a, p: { ...a.p, pantry: async () => rows } };
  };
  const full = withPantry([{ item_name: "لبن", quantity: 3 }, { item_name: "رز", quantity: 0 }]);
  const r = await execRemindMember("u-mama", { to: "علي", text: "هات لبن وانت راجع" }, full.p, NOW);
  assert(r.startsWith("stocked:"), r);
  assertStringIncludes(r, "3 لبن");
  assertEquals(full.rows.length, 0);
  const sure = withPantry([{ item_name: "لبن", quantity: 3 }]);
  await execRemindMember("u-mama", { to: "علي", text: "هات لبن", even_if_stocked: true }, sure.p, NOW);
  assertEquals(sure.rows.length, 1);
  const low = withPantry([{ item_name: "لبن", quantity: 1 }]);
  await execRemindMember("u-mama", { to: "علي", text: "هات لبن" }, low.p, NOW);
  assertEquals(low.rows.length, 1, "at the threshold it is not «enough»");
  const failed = withPantry(null);
  await execRemindMember("u-mama", { to: "علي", text: "هات لبن" }, failed.p, NOW);
  assertEquals(failed.rows.length, 1, "a failed pantry read never blocks the request");
  // «لبنة» مش «لبن»: الاسم لازم يبقى كلمة كاملة.
  assertEquals(stockedItemIn("هات لبنة", [{ item_name: "لبن", quantity: 5 }]), null);
  // تذكير مش مشوار: المخزن مالوش دعوة.
  const rem = withPantry([{ item_name: "لبن", quantity: 3 }]);
  await execRemindMember("u-mama", { to: "علي", text: "فكره ان اللبن في التلاجة" }, rem.p, NOW);
  assertEquals(rem.rows.length, 1);
}));

// ── اختيار المنفّذ بالعدل وانتهاء المشاوير ──
const sara = mk("u-sara", "سارة", "member");
const stats = { "u-ali": { open: 2, doneLast7d: 3, declinedSameItem30d: 0 }, "u-sara": { open: 0, doneLast7d: 1, declinedSameItem30d: 0 }, "u-ahmed": { open: 0, doneLast7d: 0, declinedSameItem30d: 0 } };

Deno.test("unnamed errand: fairest adult is picked, reply carries the why, the child never", () => withMesh("1", async () => {
  const { p, rows } = port({ members: [mama, ahmed, ali, sara] });
  p.runnerStats = async () => stats;
  const r = await execRemindMember("u-mama", { text: "هات لبن وانت راجع" }, p, NOW);
  assert(r.startsWith("scheduled"), r);
  assertEquals(rows.length, 1);
  assertEquals(rows[0].to_user_id, "u-sara");
  assertEquals(rows[0].handoff_kind, "errand");
  assertStringIncludes(r, "طلبات سارة المفتوحة هي الأقل (0)");
  // only a child + the sender: nobody to pick
  const only = port({ members: [mama, ahmed] });
  assert((await execRemindMember("u-mama", { text: "هات لبن" }, only.p, NOW)).startsWith("no_partner"));
  assertEquals(only.rows.length, 0);
  // the house ask with no verb and no name is an errand too
  const ask = port({ members: [mama, ahmed, ali, sara] });
  ask.p.runnerStats = async () => stats;
  assert((await execRemindMember("u-mama", { text: "محتاجين لبن، حد يجيبه" }, ask.p, NOW)).startsWith("scheduled"));
  assertEquals(ask.rows[0].handoff_kind, "errand");
  assertEquals(ask.rows[0].to_user_id, "u-sara");
  // a non-errand without a name is still refused
  assertStringIncludes(await execRemindMember("u-mama", { text: "الدرس الساعة ٥" }, p, NOW), "مرفوض");
}));

Deno.test("expiry: RPC once, sender told, second run does nothing", async () => {
  const state = new Map<string, string>([["e1", "pending"]]);
  const calls: string[] = [];
  const told: Array<[string, string]> = [];
  const mkRow = (id: string): OpenErrand => ({ id, from_user_id: "u-mama", to_user_id: "u-ahmed", status: state.get(id)!, created_at: "2026-12-18T08:00:00Z", payload: { message: "هات لبن" } });
  const p: ErrandExpiryPort = {
    open: async () => [...state].filter(([, s]) => s === "pending" || s === "delivered").map(([id]) => mkRow(id)),
    expire: async (id) => { calls.push(id); state.set(id, "expired"); return { ok: true, status: "expired" }; },
    name: async () => "أحمد",
    notify: async (u, t, b) => { told.push([u, b]); },
  };
  assertEquals((await expireStaleErrands(p, NOW)).expired, 1);
  assertEquals(calls, ["e1"]);
  assertEquals(told, [["u-mama", "أحمد مارّدش على الطلب. تحب تبعته لحد تاني؟"]]);
  assertEquals((await expireStaleErrands(p, NOW)).expired, 0);
  assertEquals(calls.length, 1);
  // too young: untouched
  state.set("e2", "pending");
  const young = { ...p, open: async () => [{ ...mkRow("e2"), created_at: "2026-12-19T09:00:00Z" }] };
  assertEquals((await expireStaleErrands(young, NOW)).expired, 0);
});

Deno.test("an open errand for the same item blocks a second one until the client insists", () => withMesh("1", async () => {
  const open = [{ item: "لبن", to: "علي" }];
  const { p, rows } = port();
  p.openErrands = async () => open;
  const r = await execRemindMember("u-mama", { to: "أحمد", text: "هات لبن" }, p, NOW);
  assert(r.startsWith("already_open:"), r);
  assertStringIncludes(r, "من علي");
  assertEquals(rows.length, 0);
  // a different item still goes out
  const other = await execRemindMember("u-mama", { to: "علي", text: "هات عيش" }, p, NOW);
  assert(other.startsWith("scheduled"), other);
  // insisting sends it
  await execRemindMember("u-mama", { to: "علي", text: "هات لبن", even_if_open: true }, p, NOW);
  assertEquals(rows.length, 2);
}));

Deno.test("openErrandFor: whole-word match only, a failed read never blocks", () => {
  assertEquals(openErrandFor("هات لبنة", [{ item: "لبن", to: null }]), null);
  assertEquals(openErrandFor("هات لبن", [{ item: "لبن", to: null }])?.item, "لبن");
  assertEquals(openErrandFor("هات لبن", []), null);
});

Deno.test("errand shopping-list check: milk already on the house list -> ask first; confirmed, other item or failed read -> sent", () => withMesh("1", async () => {
  const withList = (items: string[] | null) => {
    const a = port({ members: [mama, ali] });
    return { ...a, p: { ...a.p, shoppingPending: async () => items } };
  };
  const listed = withList(["اللبن", "رز"]);
  const r = await execRemindMember("u-mama", { to: "علي", text: "هات لبن وانت راجع" }, listed.p, NOW);
  assert(r.startsWith("on_list:"), r);
  assertStringIncludes(r, "«اللبن»");
  assertEquals(listed.rows.length, 0);
  const sure = withList(["لبن"]);
  await execRemindMember("u-mama", { to: "علي", text: "هات لبن", even_if_listed: true }, sure.p, NOW);
  assertEquals(sure.rows.length, 1);
  const other = withList(["لبنة"]);
  await execRemindMember("u-mama", { to: "علي", text: "هات لبن" }, other.p, NOW);
  assertEquals(other.rows.length, 1);
  const failed = withList(null);
  await execRemindMember("u-mama", { to: "علي", text: "هات لبن" }, failed.p, NOW);
  assertEquals(failed.rows.length, 1, "a failed list read never blocks the request");
}));

Deno.test("runner outcome: 4/4 done wins the tie with the why; no outcome (failed log read) still sends", () => withMesh("1", async () => {
  const z = { open: 0, doneLast7d: 0, declinedSameItem30d: 0 };
  const { p, rows } = port({ members: [mama, ahmed, ali, sara] });
  p.runnerStats = async () => ({ "u-ali": z, "u-sara": { ...z, outcome: { offered: 4, accepted: 4, done: 4, declined: 0, unavailable: 0, medianMinutesToDone: null } } });
  const r = await execRemindMember("u-mama", { text: "هات لبن وانت راجع" }, p, NOW);
  assertEquals(rows[0].to_user_id, "u-sara");
  assertStringIncludes(r, "خلّص 4 من 4");
  const f = port({ members: [mama, ahmed, ali, sara] });
  f.p.runnerStats = async () => ({ "u-ali": z, "u-sara": z });
  assert((await execRemindMember("u-mama", { text: "هات لبن وانت راجع" }, f.p, NOW)).startsWith("scheduled"));
}));

Deno.test("purchase amount: above the 0 auto-limit asks the money holder, never the requester", () => withMesh("1", async () => {
  const { p } = port({ members: [mama, ahmed, ali] });
  p.moneyHolders = async () => ["u-mama", "u-ali"];
  const r = await execRemindMember("u-mama", { to: "علي", text: "اشتري لبن 120 جنيه" }, p, NOW);
  assertStringIncludes(r, "120 جنيه");
  assertStringIncludes(r, "مستني موافقة صاحب فلوس البيت");
  const solo = port({ members: [mama, ali] });
  solo.p.moneyHolders = async () => ["u-mama"];
  assertStringIncludes(await execRemindMember("u-mama", { to: "علي", text: "اشتري لبن 120 جنيه" }, solo.p, NOW), "مفيش حد غير العميل");
  const none = port({ members: [mama, ali] });
  assert(!(await execRemindMember("u-mama", { to: "علي", text: "هات لبن" }, none.p, NOW)).includes("جنيه"));
}));

Deno.test("solver failure falls back to asking, no throw", () => withMesh("1", async () => {
  const { p, rows } = port({ members: [mama, ali, sara] });
  p.runnerStats = async () => { throw new Error("db down"); };
  const r = await execRemindMember("u-mama", { text: "هات لبن وانت راجع" }, p, NOW);
  assert(!r.startsWith("scheduled"), r);
  assertEquals(rows.length, 0);
}));

Deno.test("purchase amount: Arabic words parse via parseAmountEgp (ألف ونص), amount_egp still wins", () => withMesh("1", async () => {
  const { p } = port({ members: [mama, ali] });
  p.moneyHolders = async () => ["u-mama", "u-ali"];
  assertStringIncludes(await execRemindMember("u-mama", { to: "علي", text: "اشتري تلاجة بـ ٢ ألف ونص" }, p, NOW), "2500 جنيه");
  assertStringIncludes(await execRemindMember("u-mama", { to: "علي", text: "اشتري لبن 120 جنيه", amount_egp: 80 }, p, NOW), "80 جنيه");
}));

Deno.test("errand text naming a store puts place in the payload", () => withMesh("1", async () => {
  const { p, rows } = port();
  await execRemindMember("u-mama", { to: "أحمد", text: "هات لبن من كارفور وإنت راجع" }, p, NOW);
  assertEquals(rows[0].payload.place, "كارفور");
}));

function lifecyclePort(initial: RequestRow, approversList: string[] = ["u-dad"]) {
  const row: RequestRow = { ...initial, payload: { ...initial.payload } };
  const calls: unknown[][] = [];
  const notifications: Array<{ userId: string; title: string; body: string; errandId?: string }> = [];
  const p: RequestAnswerPort = {
    get: async (id, u) => (id === row.id && u === row.to_user_id ? row : null),
    getAny: async (id) => (id === row.id ? row : null),
    answer: async () => ({ ok: true, status: "accepted" }),
    unavailable: async (id, u, alt) => {
      calls.push(["unavailable", id, u, alt]);
      if (u !== row.to_user_id) return { ok: false, reason: "not_found" };
      if (row.status !== "accepted") return { ok: false, reason: "not_accepted" };
      row.status = alt ? "alt_proposed" : "unavailable";
      row.alt_item = alt;
      return { ok: true, status: row.status };
    },
    altAnswer: async (id, u, ok) => {
      calls.push(["altAnswer", id, u, ok]);
      if (u !== row.from_user_id) return { ok: false, reason: "not_found" };
      if (row.status !== "alt_proposed") return { ok: true, already: true, status: row.status };
      row.status = ok ? "alt_accepted" : "unavailable";
      if (ok) row.item_name = row.alt_item;
      return { ok: true, status: row.status };
    },
    done: async (id, u, paidFrom, amount, item, qty) => {
      calls.push(["done", id, u, paidFrom, amount, item, qty]);
      if (u !== row.to_user_id) return { ok: false, reason: "not_found" };
      if (paidFrom === "house") {
        row.status = "awaiting_approval";
        row.house_amount = amount;
        row.item_name = item;
        row.item_qty = qty;
        return { ok: true, status: "awaiting_approval" };
      }
      row.status = "done";
      row.paid_from = "own";
      row.item_name = item;
      row.item_qty = qty;
      return { ok: true, status: "done", paid_from: "own" };
    },
    approve: async (id, u, ok) => {
      calls.push(["approve", id, u, ok]);
      if (!approversList.includes(u)) return { ok: false, reason: "not_found" };
      if (row.status !== "awaiting_approval") return { ok: true, already: true, status: row.status };
      row.status = ok ? "done" : "approval_declined";
      if (!ok) {
        row.house_amount = null;
        row.paid_from = null;
      }
      return { ok: true, status: row.status, ...(ok ? { paid_from: "house" } : {}) };
    },
    approvers: async () => approversList,
    name: async (u) => ({ "u-ahmed": "أحمد", "u-mama": "ماما", "u-dad": "بابا" }[u] ?? null),
    notify: async (userId, title, body, _typed, errandId) => {
      notifications.push({ userId, title, body, errandId });
    },
  };
  return { p, row, calls, notifications };
}

Deno.test("errand callbacks: unavailable, alternative accept/refuse, approve/decline", () => withMesh("1", async () => {
  const gone = lifecyclePort({ id: "e-u", status: "accepted", from_user_id: "u-mama", to_user_id: "u-ahmed", family_id: "fam", payload: { message: "لبن" } });
  // الضغطة سؤال: مفيش RPC ولا إشعار لحد ما البديل (أو «مفيش») يوصل.
  assertEquals(await answerErrandCallback("er:e-u:u", "u-ahmed", gone.p), "لقيت بديل؟ اكتبه، أو اكتب «مفيش»:");
  assertEquals(gone.calls.length, 0);
  const rU = await execErrandUnavailable("u-ahmed", "e-u", null, gone.p);
  assertStringIncludes(String(rU), "مش موجود");
  assertEquals(gone.calls[0], ["unavailable", "e-u", "u-ahmed", null]);
  assertEquals(gone.notifications[0].userId, "u-mama");
  const doneRow = lifecyclePort({ id: "e-u2", status: "done", from_user_id: "u-mama", to_user_id: "u-ahmed", family_id: "fam", payload: { message: "لبن" } });
  assertEquals(await answerErrandCallback("er:e-u2:u", "u-ahmed", doneRow.p), "الطلب ده اتقفل قبل كده.");
  const withAlt = lifecyclePort({ id: "e-u3", status: "accepted", from_user_id: "u-mama", to_user_id: "u-ahmed", family_id: "fam", payload: { message: "لبن" } });
  await execErrandUnavailable("u-ahmed", "e-u3", "لبن خالي الدسم", withAlt.p);
  assertEquals(withAlt.calls[0], ["unavailable", "e-u3", "u-ahmed", "لبن خالي الدسم"]);

  const altOk = lifecyclePort({ id: "e-ly", status: "alt_proposed", from_user_id: "u-mama", to_user_id: "u-ahmed", family_id: "fam", alt_item: "لبن خالي الدسم", payload: { message: "لبن" } });
  assertEquals(await answerErrandCallback("er:e-ly:ly", "u-mama", altOk.p), "وافق على البديل، هيجيبه");
  assertEquals(altOk.notifications[0].userId, "u-ahmed");
  assertEquals(altOk.notifications[0].errandId, "e-ly");

  const altNo = lifecyclePort({ id: "e-ln", status: "alt_proposed", from_user_id: "u-mama", to_user_id: "u-ahmed", family_id: "fam", alt_item: "جبنة", payload: { message: "لبن" } });
  assertEquals(await answerErrandCallback("er:e-ln:ln", "u-mama", altNo.p), "مش موجود");
  assertEquals(altNo.notifications[0].userId, "u-ahmed");
  assertEquals(altNo.notifications[0].errandId, undefined);

  const appOk = lifecyclePort({ id: "e-py", status: "awaiting_approval", from_user_id: "u-mama", to_user_id: "u-ahmed", family_id: "fam", item_name: "لبن", house_amount: 45, payload: { message: "لبن" } });
  assertEquals(await answerErrandCallback("er:e-py:py", "u-dad", appOk.p), "اتجاب ✓");
  assertEquals(appOk.notifications.map((n) => n.userId), ["u-ahmed", "u-mama"]);

  const appNo = lifecyclePort({ id: "e-pn", status: "awaiting_approval", from_user_id: "u-mama", to_user_id: "u-ahmed", family_id: "fam", item_name: "لبن", house_amount: 45, payload: { message: "لبن" } });
  assertEquals(await answerErrandCallback("er:e-pn:pn", "u-dad", appNo.p), "فلوس البيت اترفضت، ادفع من جيبك");
  assertEquals(appNo.notifications[0].userId, "u-ahmed");
  assertEquals(appNo.notifications[0].errandId, "e-pn");
}));

Deno.test("errand callbacks: bought flow prompts paid-from / amount and blocks house after decline", () => withMesh("1", async () => {
  const acc = lifecyclePort({ id: "e-b", status: "accepted", from_user_id: "u-mama", to_user_id: "u-ahmed", family_id: "fam", payload: { message: "لبن" } });
  assertEquals(await answerErrandCallback("er:e-b:b", "u-ahmed", acc.p), "دفعت منين؟");
  assertEquals(await answerErrandCallback("er:e-b:bo", "u-ahmed", acc.p), "اكتب المبلغ (مثلاً 45):");
  assertEquals(await answerErrandCallback("er:e-b:bh", "u-ahmed", acc.p), "اكتب المبلغ (مثلاً 45):");

  const dec = lifecyclePort({ id: "e-d", status: "approval_declined", from_user_id: "u-mama", to_user_id: "u-ahmed", family_id: "fam", payload: { message: "لبن" } });
  assertEquals(await answerErrandCallback("er:e-d:b", "u-ahmed", dec.p), "اكتب المبلغ (مثلاً 45):");
  assertEquals(await answerErrandCallback("er:e-d:bh", "u-ahmed", dec.p), "الطلب مش في مرحلة تسمح بكده دلوقتي");
  assertEquals(await answerErrandCallback("er:e-d:bo", "u-ahmed", dec.p), "اكتب المبلغ (مثلاً 45):");
}));

Deno.test("execErrandDone: own closes and notifies asker; house waits and notifies approvers with errandId", () => withMesh("1", async () => {
  const own = lifecyclePort({ id: "e-o", status: "accepted", from_user_id: "u-mama", to_user_id: "u-ahmed", family_id: "fam", payload: { message: "لبن" } });
  assertEquals(await execErrandDone("u-ahmed", { id: "e-o", paidFrom: "own", amount: 30, item: "لبن" }, own.p), "اتجاب ✓");
  assertEquals(own.calls[0], ["done", "e-o", "u-ahmed", "own", 30, "لبن", 1]);
  assertEquals(own.notifications[0].userId, "u-mama");

  const house = lifecyclePort({ id: "e-h", status: "accepted", from_user_id: "u-mama", to_user_id: "u-ahmed", family_id: "fam", payload: { message: "لبن" } }, ["u-dad", "u-ahmed"]);
  assertEquals(await execErrandDone("u-ahmed", { id: "e-h", paidFrom: "house", amount: 45, item: "لبن", qty: 2 }, house.p), "مستني موافقة على فلوس البيت");
  assertEquals(house.notifications.map((n) => [n.userId, n.errandId]), [["u-dad", "e-h"]]);
}));
