// Made-up names only.
import { assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { inDialect } from "../_shared/gulfWording.ts";
import { agreedParts, type Appt, changedParts, changeText, type DayPart, NOBODY_MEDICAL_WORDS, runDayChange } from "./dayChange.ts";
import type { AgentHandoffRecord, MeshMember } from "../_shared/familyAgentMesh.ts";
import { nameBook, readYesToOffer, readYesToTell } from "./familyQuestion.ts";
import { freeAskTracker, matterOf } from "./execAgentAsk.ts";
import { type DayHandoffPort, execFamilyDay } from "./familyDayTool.ts";
import { freshContext } from "./validators.ts";

type Row = Record<string, unknown>;
const ME = "11111111-1111-4111-8111-111111111111";
const NOURA = "22222222-2222-4222-8222-222222222222";

/** Filters what the code filters by; `or` and json paths are left to the caller of the fake. */
function fakeSb(tables: Record<string, Row[]>, log: string[] = [], broken: string[] = [], rpc: () => unknown = () => ({ data: null, error: null })) {
  return {
    from: (table: string) => {
      log.push(table);
      let rows = tables[table] ?? [], single = false;
      const b: Record<string, unknown> = {};
      for (const m of ["select", "order", "limit", "or", "is", "like"]) b[m] = () => b;
      b.eq = (c: string, v: unknown) => (rows = rows.filter((r) => !(c in r) || r[c] === v), b);
      b.in = (c: string, v: unknown[]) => (rows = rows.filter((r) => !(c in r) || v.includes(r[c])), b);
      b.not = (c: string) => (rows = rows.filter((r) => r[c] != null), b);
      b.gte = (c: string, v: string) => (rows = rows.filter((r) => !(c in r) || String(r[c]) >= v), b);
      b.lte = b.lt = (c: string, v: string) => (rows = rows.filter((r) => !(c in r) || String(r[c]) <= v), b);
      b.maybeSingle = () => (single = true, b);
      b.insert = (r: Row) => ((tables[table] ??= []).push({ ...r }), Promise.resolve({ error: null }));
      b.then = (ok: (v: unknown) => unknown) =>
        Promise.resolve(broken.includes(table) ? { data: null, error: { message: "boom" } } : { data: single ? rows[0] ?? null : rows, error: null }).then(ok);
      return b;
    },
    rpc: (name: string) => (log.push(name), Promise.resolve(rpc())),
    // deno-lint-ignore no-explicit-any
  } as any;
}

const mem = (userId: string, alias: string, role = "member"): MeshMember =>
  ({ userId, memberId: `m-${alias}`, alias, role, chatId: null, familyId: "fam", memberKind: null, birthYear: null });

Deno.test("an applied part carries what it was agreed on, and its words are as before", async () => {
  const before = Deno.env.get("ZAD_FAMILY_MESH");
  Deno.env.set("ZAD_FAMILY_MESH", "1");
  try {
    const sent: AgentHandoffRecord[] = [];
    const port: DayHandoffPort = {
      household: () => Promise.resolve({ sender: mem(ME, "سالم", "admin"), members: [mem(ME, "سالم"), mem(NOURA, "نورة")] }),
      insert: (r) => (sent.push(r), Promise.resolve(null)),
      dayParts: () => Promise.resolve([]),
    };
    const sb = fakeSb({
      family_members: [{ user_id: ME, family_id: "fam", is_home: true, role: "admin" }],
      zad_users: [{ id: ME, timezone: "Africa/Cairo", country: "EG" }],
      zad_appointments: [{ id: "a1", title: "دكتور", kind: "medical", starts_at: "2026-12-20T15:00:00Z", user_id: ME, status: "upcoming", for_person: "نورة" }],
    });
    const out = await execFamilyDay(sb, ME, { day: "2026-12-20" }, freshContext(ME), port);
    const key = out.match(/plan_key=(\S+)/)![1];
    await execFamilyDay(sb, ME, { day: "2026-12-20", action: "apply", plan_key: key }, { ...freshContext(ME), said: "اه" }, port);
    assertEquals(sent[0].payload.tasks, [{ id: "a1", title: "دكتور", start: "2026-12-20T15:00:00.000Z", end: (sent[0].payload.tasks as Row[])[0].end }]);
    assertEquals(String(sent[0].payload.message).includes("2026-12-20T"), false);
  } finally {
    before === undefined ? Deno.env.delete("ZAD_FAMILY_MESH") : Deno.env.set("ZAD_FAMILY_MESH", before);
  }
});

const SAMI = "33333333-3333-4333-8333-333333333333";
const NOW = Date.parse("2026-12-20T06:00:00Z");
const task = { id: "a1", title: "دكتور الأسنان", start: "2026-12-20T13:00:00.000Z", end: "2026-12-20T14:00:00.000Z" };
const part = (extra: Partial<DayPart> = {}): DayPart => ({
  id: "p1", from_user_id: ME, to_user_id: NOURA, status: "accepted", done_at: null, payload: { day: "2026-12-20", tasks: [task] }, alias: "نورة", ...extra,
});
const appt = (starts_at = task.start, extra: Partial<Appt> = {}): Appt =>
  ({ id: "a1", title: task.title, kind: "medical", starts_at, status: "upcoming", user_id: ME, for_person: "أمل", ...extra });
const own = (user_id: string, starts_at: string): Appt => appt(starts_at, { id: `o-${user_id}`, title: "سر نورة", kind: "private", user_id, for_person: null });
const LATER = "2026-12-20T15:00:00+00:00";
const kinds = (p: DayPart[], a: Appt[]) => changedParts(p, a, NOW).map((c) => `${c.kind}:${c.busy}`);

Deno.test("only a change that touches the one who agreed speaks", () => {
  assertEquals(kinds([part()], [appt()]), []);
  assertEquals(kinds([part()], [appt("2026-12-20T13:05:00Z")]), []);
  assertEquals(kinds([part()], [appt(LATER)]), ["moved:false"]);
  assertEquals(kinds([part()], [appt(LATER), own(NOURA, LATER)]), ["moved:true"]);
  assertEquals(kinds([part()], [appt(), own(NOURA, "2026-12-20T13:30:00Z")]), ["clash:true"]);
  assertEquals(kinds([part()], [appt(task.start, { status: "cancelled" })]), ["cancelled:false"]);
  assertEquals(kinds([part()], []), ["cancelled:false"]);
  assertEquals(kinds([part({ status: "done", done_at: "2026-12-20T05:00:00Z" })], [appt(LATER)]), []);
  assertEquals(kinds([part({ status: "pending" })], [appt(LATER)]), []);
  assertEquals(changedParts([part()], [appt(LATER)], Date.parse("2026-12-20T13:00:00Z")), []);
  // The plan asked for another hour than the record still holds.
  assertEquals(kinds([part({ payload: { tasks: [{ ...task, was: LATER }] } })], [appt(LATER)]), []);
});

async function run(appts: Appt[], o: { log?: string[]; broken?: string[]; parts?: DayPart[]; tables?: Record<string, Row[]>; rpc?: () => unknown; errandLog?: Row[] } = {}) {
  const tables: Record<string, Row[]> = o.tables ?? {
    zad_agent_handoffs: (o.parts ?? [part()]).map((p) => ({ ...p })) as unknown as Row[],
    zad_appointments: appts as unknown as Row[],
    zad_errand_log: o.errandLog ?? [],
    family_members: [[ME, "سالم", "admin"], [NOURA, "نورة", "member"], [SAMI, "سامي", "member"]].map(([user_id, alias, role]) => ({ user_id, alias, role, family_id: "fam", is_home: true })),
    zad_users: [{ id: ME, timezone: "Asia/Riyadh", country: "SA" }, { id: NOURA, share_rest_times: true }, { id: SAMI, share_rest_times: true }],
  };
  const pushed: Array<[string, string]> = [];
  await runDayChange(fakeSb(tables, o.log, o.broken, o.rpc), [ME], {
    push: (uid, _t, body) => (pushed.push([uid, body]), Promise.resolve("sent")),
    word: (_u, text, names) => Promise.resolve(inDialect(text, "SA", names)),
    nowMs: NOW,
  });
  return { pushed, tables };
}

Deno.test("the sender alone is told, once, and again when it moves again", async () => {
  const appts = [appt(LATER)];
  const first = await run(appts);
  assertEquals(first.pushed.map((p) => p[0]), [ME]);
  assertStringIncludes(first.pushed[0][1], "موعد «دكتور الأسنان» صار");
  assertStringIncludes(first.pushed[0][1], "6:00 م");
  assertStringIncludes(first.pushed[0][1], "4:00 م");
  assertStringIncludes(String(first.tables.zad_chat_turns[0].text), first.pushed[0][1]);
  assertEquals((await run(appts, { tables: first.tables })).pushed, []);
  appts[0].starts_at = "2026-12-20T16:00:00+00:00";
  assertStringIncludes((await run(appts, { tables: first.tables })).pushed[0][1], "7:00 م");
  // Then the one who took it becomes busy at the new hour: that is another change.
  appts.push(own(NOURA, "2026-12-20T16:00:00+00:00"));
  assertStringIncludes((await run(appts, { tables: first.tables })).pushed[0][1], "سامي");
  assertEquals((await run(appts, { tables: first.tables })).pushed, []);
});

Deno.test("busy: another free adult is named, and nothing private is", async () => {
  const [[, text]] = (await run([appt(LATER), own(NOURA, LATER)])).pushed;
  assertStringIncludes(text, "سامي");
  assertEquals(text.includes("سر نورة"), false);
  const [[, none]] = (await run([appt(LATER), own(NOURA, LATER), own(SAMI, LATER)])).pushed;
  assertStringIncludes(none, inDialect(NOBODY_MEDICAL_WORDS.trim(), "SA"));
  const [[, off]] = (await run([appt(task.start, { status: "cancelled" })])).pushed;
  assertStringIncludes(off, "اتلغى");
});

Deno.test("«آه» to either line is read without a model, in both wordings", () => {
  const book = nameBook([{ userId: NOURA, alias: "نورة", label: "نورة" }, { userId: SAMI, alias: "سامي", label: "سامي" }] as never, [], null);
  const at = { part: part(), task: { ...task, title: "«دكتور» الأسنان" }, appt: appt(LATER, { title: "«دكتور» الأسنان" }) };
  for (const code of ["EG", "SA", "GULF"] as const) {
    const said = (c: Parameters<typeof changeText>[0], other: string | null) => inDialect(changeText(c, other, "Asia/Riyadh"), code, ["نورة", "سامي"]);
    const told = readYesToTell("اه", said({ ...at, kind: "moved", busy: false }, null), book);
    assertEquals(told?.to.map((p) => p.id), [NOURA]);
    assertStringIncludes(told!.text, "6:00 م");
    assertEquals(readYesToTell("اه", said({ ...at, appt: null, kind: "cancelled", busy: false }, null), book)?.to.map((p) => p.id), [NOURA]);
    for (const kind of ["moved", "clash"] as const) {
      const ask = readYesToOffer("اه", said({ ...at, kind, busy: true }, "سامي"), book);
      assertEquals(ask?.to.map((p) => p.id), [SAMI]);
      assertStringIncludes(ask!.text, "دكتور الأسنان");
    }
  }
});

Deno.test("Gulf words", () => {
  const nobody = changeText({ part: part(), task, appt: appt(LATER), kind: "moved", busy: true }, null, "Asia/Riyadh");
  assertEquals(inDialect(nobody, "SA", ["نورة"]) === nobody, false);
});

Deno.test("no parts is exactly one read, and a failed read sends nothing", async () => {
  const log: string[] = [];
  assertEquals((await run([], { log, parts: [] })).pushed, []);
  assertEquals(log, ["zad_agent_handoffs"]);
  for (const broken of ["zad_agent_handoffs", "zad_appointments", "zad_attention_sends"]) {
    assertEquals((await run([appt(LATER)], { broken: [broken] })).pushed, [], broken);
  }
});

const fee = (cost = 400, extra: Partial<Appt> = {}) => appt(task.start, { title: "تمرين", kind: "other", expected_cost: cost, ...extra });
const swim = { parts: [part({ payload: { day: "2026-12-20", tasks: [{ ...task, title: "تمرين" }] } })] };
const budget = (available: number | null, items: Array<[string, number]> = [["a1", 400]]) => () => ({
  data: { available, currency: "SAR", committed_items: items.map(([appointment_id, amount]) => ({ appointment_id, amount })) },
  error: null,
});

Deno.test("money: covered, unknown, no fee or a failing RPC says nothing", async () => {
  assertEquals((await run([fee()], { rpc: budget(0) })).pushed, []);
  assertEquals((await run([fee()], { rpc: budget(null) })).pushed, []);
  assertEquals((await run([fee()], { rpc: () => ({ data: null, error: { message: "boom" } }) })).pushed, []);
  assertEquals((await run([fee()], { rpc: () => { throw new Error("down"); } })).pushed, []);
  const log: string[] = [];
  assertEquals((await run([appt()], { log, rpc: budget(-150) })).pushed, []);
  assertEquals(log.includes("zad_budget_state"), false);
});

Deno.test("money: short is said to the asker once, with the numbers", async () => {
  const first = await run([fee()], { ...swim, rpc: budget(-150) });
  assertEquals(first.pushed.map((p) => p[0]), [ME]);
  for (const x of ["400", "250", "150", "«تمرين»"]) assertStringIncludes(first.pushed[0][1], x);
  assertStringIncludes(String(first.tables.zad_chat_turns[0].text), first.pushed[0][1]);
  assertEquals((await run([fee()], { tables: first.tables, rpc: budget(-300) })).pushed, []);
});

Deno.test("money: medical is never postponed, private is never named", async () => {
  const [[, med]] = (await run([fee(400, { kind: "medical" })], { rpc: budget(-900) })).pushed;
  assertStringIncludes(med, "400");
  assertEquals(med.includes("نأجل"), false);
  const [[, hidden]] = (await run([fee(400, { kind: "private", title: "سر" })], { ...swim, rpc: budget(-150) })).pushed;
  assertStringIncludes(hidden, inDialect("نأجل الميعاد", "SA"));
  assertEquals(hidden.includes("سر") || hidden.includes("تمرين") || hidden.includes("«"), false);
});

Deno.test("money: another change goes first and the money is not read", async () => {
  const log: string[] = [];
  const [[, text]] = (await run([fee(400, { starts_at: LATER })], { log, rpc: budget(-150) })).pushed;
  assertStringIncludes(text, "بدل");
  assertEquals(log.includes("zad_budget_state"), false);
});

// Live exam, 31 Dec: كريم said «أيوه أقدر» in the chat, the doctor moved from four to six, and nobody was told.
const doctor = { id: "a1", title: "دكتور ماما", kind: "medical", starts_at: task.start };
const chatYes = (answer: string, extra: Row = {}) =>
  part({
    id: "q1", status: "done", done_at: "2026-12-20T05:00:00Z", handoff_kind: "agent_ask",
    payload: { free: true, question: "تقدر تودي ماما للدكتور؟", answer, ...matterOf("تقدر تودي ماما للدكتور؟", [doctor]), ...extra },
  } as never);

Deno.test("a question is tied to the one appointment it is about", () => {
  assertEquals(matterOf("تقدر تودي ماما للدكتور؟", [doctor, { ...doctor, id: "b", title: "مكالمة البنك" }])?.tasks.map((t) => t.id), ["a1"]);
  for (const other of ["تقدر تجيب دوا ماما؟", "امتى ميعاد دكتور ماما؟", "عايزة إيه من السوق؟"]) assertEquals(matterOf(other, [doctor]), null, other);
  assertEquals(matterOf("تقدر تودي ماما للدكتور؟", [doctor, { ...doctor, id: "b" }]), null, "two fit");
  assertEquals(matterOf("تقدر تودي ماما للدكتور؟", [{ ...doctor, kind: "private" }]), null);
});

Deno.test("a sent question keeps its appointment, and a failed read still sends it", async () => {
  const members = [{ id: ME, minor: false }, { id: NOURA, minor: false }];
  for (const broken of [false, true]) {
    const sent: Row[] = [];
    const track = freeAskTracker({
      scope: () => Promise.resolve({ members } as never), insert: (r: Row) => (sent.push(r), Promise.resolve(null)),
      coming: () => broken ? Promise.reject(new Error("boom")) : Promise.resolve([doctor]),
    }, () => NOW);
    assertEquals(await track({ fromUserId: ME, fromAlias: "منى", familyId: "fam", to: { userId: NOURA, alias: "نورة" } as never, text: "تقدر تودي ماما للدكتور؟" }), true);
    assertEquals((sent[0].payload as { tasks?: unknown[] }).tasks?.length, broken ? undefined : 1);
  }
});

Deno.test("a yes in the chat is an agreement; a no, a report that it is done or no appointment is not", () => {
  assertEquals(agreedParts([chatYes("أيوه أقدر")]).map((p) => [p.id, p.done_at]), [["q1", null]]);
  assertEquals(agreedParts([chatYes("لا مش هقدر")]), []);
  assertEquals(agreedParts([chatYes("أيوه أقدر", { notes: [{ by: NOURA, name: "نورة", at: "x", did: "وديتها", parts: [0] }] })]), []);
  assertEquals(agreedParts([chatYes("أيوه أقدر", { tasks: undefined })]), []);
  // Asked twice, or in the plan too: said once.
  assertEquals(agreedParts([chatYes("أيوه أقدر"), { ...chatYes("أيوه أقدر"), id: "q2" }, part()]).map((p) => p.id), [part().id]);
});

Deno.test("the appointment of a yes in the chat moves, then they are busy, then it is cancelled: the asker hears each once", async () => {
  const parts = [chatYes("أيوه أقدر")], appts = [appt(LATER, { title: "دكتور ماما" })];
  assertEquals((await run([appt(task.start, { title: "دكتور ماما" })], { parts })).pushed, []);
  const first = await run(appts, { parts });
  assertEquals(first.pushed.map((p) => p[0]), [ME]);
  assertStringIncludes(first.pushed[0][1], "دكتور ماما");
  assertEquals((await run(appts, { parts, tables: first.tables })).pushed, []);
  appts.push(own(NOURA, LATER));
  assertStringIncludes((await run(appts, { parts, tables: first.tables })).pushed[0][1], "سامي");
  appts[0].status = "cancelled";
  assertStringIncludes((await run(appts, { parts, tables: first.tables })).pushed[0][1], "اتلغى");
});

Deno.test("matterOf rejects info questions, generic titles, wrong day, secret words, EN/TR info & stop words, bad rows; allows مين/هل requests", () => {
  const doc = { id: "a1", title: "دكتور ماما", kind: "medical", starts_at: task.start };
  // Info / status questions with no Arabic question word
  assertEquals(matterOf("دكتور ماما الساعة ٤؟", [doc]), null);
  assertEquals(matterOf("حجزتي دكتور ماما؟", [doc]), null);
  // Generic single-word titles
  assertEquals(matterOf("تقدر تجيب دوا من الدكتور؟", [{ ...doc, title: "دكتور" }]), null);
  assertEquals(matterOf("تقدر تروح ميعاد المدرسة؟", [{ ...doc, title: "ميعاد" }]), null);
  assertEquals(matterOf("Can you go to the doctor?", [{ ...doc, title: "doctor" }]), null);
  // Wrong day explicitly named (Thu Dec 24 appt vs Monday / tomorrow question on Sun Dec 20; and day after tomorrow matches Dec 22)
  const thu = { ...doc, starts_at: "2026-12-24T13:00:00Z" };
  const tue = { ...doc, starts_at: "2026-12-22T13:00:00Z" };
  assertEquals(matterOf("تقدر تودي ماما للدكتور يوم الاتنين؟", [thu], { nowMs: NOW }), null);
  assertEquals(matterOf("تقدر تودي ماما للدكتور بكرة؟", [thu], { nowMs: NOW }), null);
  assertEquals(matterOf("تقدر تودي ماما للدكتور بعد بكرة؟", [tue], { nowMs: NOW })?.tasks[0].id, "a1");
  assertEquals(matterOf("تقدر تودي ماما للدكتور بعد بكرة؟", [thu], { nowMs: NOW }), null);
  // Morphological false positive: التمر must not link to تمرين
  assertEquals(matterOf("تقدر تجيب التمر من السوق؟", [{ ...doc, title: "تمرين", kind: "other" }]), null);
  // Canonical multi-person and MSA asks still link
  assertEquals(matterOf("مين فيكم يقدر يودي ماما للدكتور؟", [doc])?.tasks[0].id, "a1");
  assertEquals(matterOf("هل تقدر تودي ماما للدكتور؟", [doc])?.tasks[0].id, "a1");
  // Secret 2-letter word, surprise title, and private question never link
  assertEquals(matterOf("تقدر تودي ماما للدكتور؟", [{ ...doc, title: "دكتور ماما سر" }]), null);
  assertEquals(matterOf("تقدر تودي ماما للدكتور؟", [{ ...doc, title: "مفاجأة دكتور ماما" }]), null);
  assertEquals(matterOf("تقدر تودي ماما للدكتور؟ ده سر بيني وبينك", [doc]), null);
  // EN/TR info questions, EN stop-word title, stop-word + real words, and TR İ folding
  assertEquals(matterOf("When is mom doctor?", [{ ...doc, title: "mom doctor" }]), null);
  assertEquals(matterOf("Doktor saat kaçta?", [{ ...doc, title: "Doktor" }]), null);
  assertEquals(matterOf("Can you buy flowers for mom?", [{ ...doc, title: "For mom", kind: "family" }]), null);
  const forMomDoc = { ...doc, title: "For mom doctor" };
  assertEquals(matterOf("Can you take mom to the doctor?", [forMomDoc])?.tasks[0].id, "a1");
  assertEquals(
    agreedParts([part({
      id: "q-en-stop", status: "done", done_at: "2026-12-20T05:00:00Z", handoff_kind: "agent_ask",
      payload: { free: true, question: "Can you take mom to the doctor?", answer: "yes", ...matterOf("Can you take mom to the doctor?", [forMomDoc]) },
    } as never)]).map((p) => p.id),
    ["q-en-stop"],
  );
  assertEquals(matterOf("ilaç alabilir misin?", [{ ...doc, title: "İlaç" }])?.tasks[0].id, "a1");
  // Null title / invalid starts_at never throw
  assertEquals(matterOf("تقدر تودي ماما للدكتور؟", [{ ...doc, title: null }]), null);
  assertEquals(matterOf("تقدر تودي ماما للدكتور؟", [{ ...doc, starts_at: "not-a-date" }]), null);
});

Deno.test("agreedParts handles multi-part questions, newer refusals/done errands, overlapping errands, EN/TR refusals, and null payload", () => {
  const multi = (answer: string, extra: Row = {}) =>
    part({
      id: "q1", status: "done", done_at: "2026-12-20T05:00:00Z", handoff_kind: "agent_ask",
      payload: {
        free: true, question: "تقدر تودي ماما للدكتور وتجيب العيش؟", answer,
        ...matterOf("تقدر تودي ماما للدكتور وتجيب العيش؟", [doctor]), ...extra,
      },
    } as never);
  // Yes only to the OTHER part (bread) does not agree to doctor
  assertEquals(agreedParts([multi("هقدر أجيب العيش")]), []);
  // Handing off the doctor part drops Noura even though bread stays yes
  assertEquals(agreedParts([multi("أيوه أقدر", { notes: [{ by: SAMI, name: "سامي", at: "x", handed: { parts: [0], all: false } }] })]), []);
  // Finishing the OTHER part (bread) keeps the still-pending doctor agreed
  assertEquals(agreedParts([multi("أيوه أقدر", { notes: [{ by: NOURA, name: "نورة", at: "x", did: "جبت العيش", parts: [1] }] })]).map((p) => p.id), ["q1"]);
  // Newer no (or done errand) suppresses older yes on same (from, to, appt)
  assertEquals(agreedParts([{ ...chatYes("لا مش هقدر"), id: "q2" }, chatYes("أيوه أقدر")]), []);
  assertEquals(agreedParts([part({ status: "done", done_at: "2026-12-20T05:00:00Z" }), chatYes("أيوه أقدر")]), []);
  // Multi-task errand overlap trims already-seen task
  const p1 = part({ id: "p1", payload: { day: "2026-12-20", tasks: [task] } });
  const p2 = part({ id: "p2", payload: { day: "2026-12-20", tasks: [task, { ...task, id: "a2", title: "تمرين" }] } });
  assertEquals(agreedParts([p1, p2]).map((p) => [p.id, p.payload?.tasks?.map((t) => t.id)]), [["p1", ["a1"]], ["p2", ["a2"]]]);
  // EN/TR refusal with "ok" is not a yes
  const enDoc = { ...doctor, title: "mom doctor" };
  const enAsk = (answer: string) => part({
    id: "qe", status: "done", done_at: "2026-12-20T05:00:00Z", handoff_kind: "agent_ask",
    payload: { free: true, question: "Can you take mom to the doctor?", answer, ...matterOf("Can you take mom to the doctor?", [enDoc]) },
  } as never);
  assertEquals(agreedParts([enAsk("No, ok maybe another day")]), []);
  assertEquals(agreedParts([enAsk("Ok, I can't make it")]), []);
  assertEquals(agreedParts([enAsk("Hayır, ok")]), []);
  // Null payload on agent_ask never crashes
  assertEquals(agreedParts([part({ id: "q0", status: "done", handoff_kind: "agent_ask", payload: null } as never)]), []);
});

Deno.test("chat yes followed by day-plan errand (or midnight TZ shortfall) does not tell the asker twice", async () => {
  // Same move notified via q1, then p1 enters for same (ME, NOURA, a1)
  const appts = [appt(LATER, { title: "دكتور ماما" })];
  const first = await run(appts, { parts: [chatYes("أيوه أقدر")] });
  assertEquals(first.pushed.length, 1);
  first.tables.zad_agent_handoffs.unshift({ ...part() } as unknown as Row);
  assertEquals((await run(appts, { tables: first.tables })).pushed, []);

  // 01:00 AM Riyadh (22:00Z) money shortfall: chat yes (UTC day) then errand (local day) notifies once
  const midnightUtc = "2026-12-20T22:00:00.000Z";
  const midFee = fee(400, { starts_at: midnightUtc, title: "تمرين الكورة" });
  const qMid = part({
    id: "qm", status: "done", done_at: "2026-12-20T05:00:00Z", handoff_kind: "agent_ask",
    payload: {
      free: true, question: "تقدر تروح تمرين الكورة؟", answer: "أيوه أقدر",
      ...matterOf("تقدر تروح تمرين الكورة؟", [{ id: "a1", title: "تمرين الكورة", kind: "other", starts_at: midnightUtc }]),
    },
  } as never);
  const pMid = part({
    id: "pm", payload: { day: "2026-12-21", tasks: [{ id: "a1", title: "تمرين الكورة", start: midnightUtc, end: "2026-12-20T23:00:00.000Z" }] },
  });
  const m1 = await run([midFee], { parts: [qMid], rpc: budget(-150) });
  assertEquals(m1.pushed.length, 1);
  m1.tables.zad_agent_handoffs.unshift({ ...pMid } as unknown as Row);
  assertEquals((await run([midFee], { tables: m1.tables, rpc: budget(-150) })).pushed, []);
});

Deno.test("«ماقدرتش» on a plan part: the asker hears once, one suggestion for that part, ordered fairly, with no reason", async () => {
  const declined = { ...part({ status: "declined" }), handoff_kind: "errand" } as DayPart;
  const errandLog = [{ handoff_id: "p1", from_status: "done", to_status: "declined" }];
  const first = await run([appt(task.start)], { parts: [declined], errandLog });
  assertEquals(first.pushed.map((p) => p[0]), [ME]);
  assertStringIncludes(first.pushed[0][1], "سامي");
  assertEquals(/السبب|ماقدر.*عشان|ذنب|تقصير/.test(first.pushed[0][1]), false);
  // The same change is told once.
  assertEquals((await run([appt(task.start)], { parts: [declined], errandLog, tables: first.tables })).pushed, []);
  // Nobody else free: the suggestion is to take it off, and there is still exactly one line. A refusal before agreeing says nothing.
  assertEquals((await run([appt(task.start)], { parts: [declined], errandLog: [{ handoff_id: "p1", from_status: "pending", to_status: "declined" }] })).pushed, []);
  // Parts already done are not spoken of.
  assertEquals(kinds([part({ status: "done", done_at: "2026-12-20T05:00:00Z" })], [appt(LATER)]), []);
});
