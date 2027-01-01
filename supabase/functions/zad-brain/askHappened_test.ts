import { assert, assertEquals } from "jsr:@std/assert@1";
import { inDialect } from "../_shared/gulfWording.ts";
import { type AskedPart, answerOf, chatDue, happenedAnswer, happenedPartText, happenedText, mayAnswerHappened, overdue, runAskHappened } from "./askHappened.ts";
import type { Appt } from "./dayChange.ts";
import type { AskRow } from "./execAgentAsk.ts";
import { familyReport } from "./familyReport.ts";
import type { FamilyTurnPort } from "./familyQuestionTurn.ts";
import { nameBook, readYesToTell } from "./familyQuestion.ts";

const NOW = Date.parse("2026-12-28T15:00:00Z"), TZ = "Asia/Riyadh";
const iso = (min: number) => new Date(NOW + min * 60_000).toISOString();
const part = (end: number, more: Partial<AskedPart> = {}): AskedPart => ({
  id: "h1", from_user_id: "a", to_user_id: "b", status: "done", done_at: null,
  payload: { plan_key: "k", tasks: [{ id: "t1", title: "الخياط", start: iso(end - 60), end: iso(end) }] }, ...more,
});
const appt = (status = "upcoming", kind: string | null = null): Appt =>
  ({ id: "t1", title: "الخياط", kind, starts_at: iso(-120), status, user_id: "a", for_person: null });

Deno.test("overdue: only 45 min to 12 h after the end, agreed, not done, appointment still upcoming", () => {
  const n = (p: AskedPart, a: Appt[] = [appt()]) => overdue([p], a.map((x) => ({ ...x, starts_at: p.payload!.tasks![0].start })), NOW).length;
  assertEquals(n(part(-60)), 1);
  assertEquals(n(part(-60, { status: "accepted" })), 1);
  assertEquals(n(part(-30)), 0); // not yet
  assertEquals(n(part(-13 * 60)), 0); // too old
  assertEquals(n(part(-60, { done_at: iso(-10) })), 0);
  assertEquals(n(part(-60, { status: "declined" })), 0);
  // Said «لسه» or «عملت جزء»: not asked again, and never treated as not done.
  assertEquals(n(part(-60, { said: "not_yet" })), 0);
  assertEquals(n(part(-60, { said: "partial" })), 0);
  assertEquals(n(part(-60), [appt("done")]), 0);
  assertEquals(n(part(-60), [appt("cancelled")]), 0);
  assertEquals(n(part(-60), []), 0); // deleted
});

Deno.test("an appointment that moved is asked about after its new hour, and one the plan itself moved after the agreed hour", () => {
  assertEquals(overdue([part(-60)], [{ ...appt(), starts_at: iso(60) }], NOW).length, 0);
  assertEquals(overdue([part(-240)], [{ ...appt(), starts_at: iso(-120) }], NOW)[0].task.start, iso(-120));
  const planned = part(-60);
  planned.payload!.tasks![0].was = iso(60);
  assertEquals(overdue([planned], [{ ...appt(), starts_at: iso(60) }], NOW).length, 1);
});

Deno.test("a late answer still counts", () => {
  const late = NOW + 20 * 3_600_000;
  assertEquals([overdue([part(-60)], [appt()], late).length, overdue([part(-60)], [appt()], late, 36 * 3_600_000).length], [0, 1]);
});

Deno.test("a private appointment is only «الميعاد»", () => {
  const text = happenedText(overdue([part(-60)], [appt("upcoming", "private")], NOW)[0], TZ);
  assert(text.startsWith("الميعاد كان الساعة "), text);
  assert(!text.includes("الخياط"), text);
});

async function answer(said: string, last: string) {
  const closed: string[] = [], heard: string[] = [], answers: string[] = [];
  const out = await happenedAnswer(
    said,
    {
      mine: () => Promise.resolve({ parts: [part(-60)], appts: [appt()], timeZone: TZ, names: { a: "سارة", b: "نورة" } }),
      answer: (id, a) => (a === "done" && closed.push(id), answers.push(`${id}:${a}`), Promise.resolve(true)),
    },
    () => Promise.resolve({ text: last }),
    (to, _title, body) => (heard.push(`${to}: ${body}`), Promise.resolve()),
    () => Promise.resolve("نورة"),
    NOW,
  );
  return { out, closed, heard, answers };
}
Deno.test("the four answers are written, each with its own short reply, and silence writes nothing", async () => {
  const table: Array<[string, string | null, string | null]> = [
    ["آه", "done", null], ["لسه", "not_yet", "not_yet"], ["ماقدرتش", "cant", "cant"], ["عملت جزء منها", "partial", "partial"],
  ];
  for (const [said, , want] of table.filter((r) => r[2])) {
    const { out, answers, closed, heard } = await answer(said, LINE);
    assertEquals(answers, [`h1:${want}`], said);
    assertEquals([closed, heard, out?.closed], [[], [], false], said);
    assert(!/ليه|السبب/.test(out!.reply), said);
  }
  const done = await answer("آه", LINE);
  assertEquals(done.answers, ["h1:done"]);
  const silent = await answer("تمام شكرا", LINE);
  assertEquals([silent.out, silent.answers], [null, []]);
  for (const s of ["مقدرتش", "ما لحقت", "ملحقتش", "ما عرفتش", "جبت نصها", "اشتريت اللبن بس", "اشتريت العيش والجبنة بس"]) {
    assert(answerOf(s) !== null, s);
  }
});

const LINE = happenedText(overdue([part(-60)], [appt()], NOW)[0], TZ);

Deno.test("«آه» closes the part and the asker hears, in either dialect", async () => {
  for (const last of [LINE, inDialect(LINE, "SA")]) {
    for (const said of ["آه", "حصل", "خلصته", "أيوه خلصته"]) {
      const { out, closed, heard } = await answer(said, last);
      assertEquals(closed, ["h1"], said);
      assertEquals(heard, ["a: ميعاد «الخياط»: خلصت."]);
      assertEquals(out?.reply, "تمام، بلّغت سارة.");
    }
  }
});

Deno.test("«لسه» leaves it open and offers a line that «آه» can send", async () => {
  const { out, closed, heard } = await answer("لأ لسه", LINE);
  assertEquals([closed, heard], [[], []]);
  const book = nameBook([{ userId: "a", alias: "سارة", label: "" }] as unknown as Parameters<typeof nameBook>[0], [], null);
  for (const reply of [out!.reply, inDialect(out!.reply, "SA")]) {
    assert(reply.includes("أبلّغ سارة: «ميعاد الخياط لسه ماتمش»؟"), reply);
    assertEquals(readYesToTell("آه", reply, book)?.text, "ميعاد الخياط لسه ماتمش");
  }
});

Deno.test("a bare «آه» after another Zad question closes nothing", async () => {
  for (const last of ["تحب أبلّغ سارة: «ميعاد الخياط لسه ماتمش»؟", "ميعاد «البنك» كان الساعة 3. حصل؟", "تحب أضيف تمر؟", ""]) {
    const { out, closed } = await answer("آه", last);
    assertEquals([out, closed], [null, []], last);
  }
});

Deno.test("everyday sentences are not an answer", () => {
  for (const s of ["لا تنسى الحليب", "اه بس الخياط كان مقفل", "حصل ايه في الخطة؟", "تم شراء التمر", "لسه فاضل ايه", "خلصت الفلوس", "نعم سجل ٥٠ ريال"]) {
    assert(!mayAnswerHappened(s), s);
  }
});

Deno.test("familyReport answers it before anything else", async () => {
  const port = {
    lastSaid: () => Promise.resolve({ text: LINE }),
    happened: { mine: () => Promise.resolve({ parts: [part(-60)], appts: [appt()], timeZone: TZ, names: { a: "سارة" } }), answer: () => Promise.resolve(true) },
    who: { sender: () => Promise.resolve({ alias: "نورة" }) },
    asks: { notify: () => Promise.resolve() },
  } as unknown as FamilyTurnPort;
  const out = await familyReport("b", "خلصته", port, NOW);
  assertEquals([out?.whole, out?.reply], [true, "تمام، بلّغت سارة."]);
});

type Row = Record<string, unknown>;
function fakeSb(tables: Record<string, Row[]>) {
  return {
    from: (table: string) => {
      let rows = tables[table] ?? [], single = false;
      const b: Record<string, unknown> = {};
      for (const m of ["select", "order", "limit", "or", "is", "gte", "lt", "lte", "not", "like"]) b[m] = () => b;
      b.eq = (c: string, v: unknown) => (rows = rows.filter((r) => !(c in r) || r[c] === v), b);
      b.in = (c: string, v: unknown[]) => (rows = rows.filter((r) => !(c in r) || v.includes(r[c])), b);
      b.maybeSingle = () => (single = true, b);
      b.insert = (r: Row) => ((tables[table] ??= []).push({ ...r }), Promise.resolve({ error: null }));
      b.then = (ok: (v: unknown) => unknown) => Promise.resolve({ data: single ? rows[0] ?? null : rows, error: null }).then(ok);
      return b;
    },
    rpc: () => Promise.resolve({ data: null, error: null }),
    // deno-lint-ignore no-explicit-any
  } as any;
}

const world = (kind = "member"): Record<string, Row[]> => ({
  zad_agent_handoffs: [{ ...part(-60), handoff_kind: "errand" } as unknown as Row],
  zad_appointments: [appt() as unknown as Row],
  family_members: [["a", "سارة", "admin", "adult"], ["b", "نورة", "member", kind]]
    .map(([user_id, alias, role, kind]) => ({ user_id, alias, role, child_mode: kind === "child", family_id: "fam", is_home: true })),
  zad_users: [{ id: "a", timezone: TZ }, { id: "b", timezone: TZ }],
});

async function cron(tables: Record<string, Row[]>, result = "sent", now = NOW) {
  const pushed: string[] = [];
  await runAskHappened(fakeSb(tables), {
    push: (to, _t, text) => (pushed.push(`${to}: ${text}`), Promise.resolve(result as "sent")),
    word: (_u, text) => Promise.resolve(text),
  }, new Date(now));
  return pushed;
}

Deno.test("the cron asks the one who took it, once; not a child, not at night, later when capped", async () => {
  const tables = world();
  assertEquals(await cron(tables), [`b: ${LINE}`]);
  assertEquals(tables.zad_chat_turns.length, 1);
  assertEquals(await cron(tables), []); // told already
  assertEquals(await cron(world("child")), []);
  const night = world();
  night.zad_agent_handoffs = [{ ...part(9 * 60 - 60), handoff_kind: "errand" } as unknown as Row];
  night.zad_appointments = [{ ...appt(), starts_at: iso(9 * 60 - 120) } as unknown as Row];
  assertEquals(await cron(night, "sent", NOW + 9 * 3_600_000), []); // midnight in Riyadh
  const capped = world();
  await cron(capped, "capped");
  assertEquals([capped.zad_chat_turns, capped.zad_attention_sends], [undefined, undefined]);
});

const ago = (h: number) => new Date(NOW - h * 3_600_000).toISOString();
const ask = (hours = 5, question = "تجيب الخبز وتغسل السيارة", answer = "أبشر"): AskRow => ({
  id: "q1", from_user_id: "a", to_user_id: "b", family_id: "fam", status: "done", created_at: ago(hours), done_at: ago(hours),
  payload: { free: true, question, answer, from_alias: "سارة", to_alias: "نورة" },
});
const NAMES = ["سارة", "نورة"];

Deno.test("chat ask: due only when quiet, at most a day, yes, something to do", () => {
  const n = (r: AskRow) => chatDue([r], NAMES, NOW).length;
  assertEquals(n(ask()), 2);
  assertEquals(n(ask(3)), 0); // too early
  assertEquals(n(ask(29)), 0); // too old
  assertEquals(n(ask(5, "تجيب الخبز", "لا ما أقدر")), 0);
  assertEquals(n(ask(5, "فاضي بكره؟")), 0);
  assertEquals(n(ask(30, "فاضي بكره؟")), 0);
  assertEquals(n(ask(5, "تجيب هدية المفاجأة")), 0);
  const done = ask();
  done.payload.notes = [{ by: "b", name: "نورة", at: ago(5), did: "خلصت", parts: [0, 1] }];
  assertEquals(n(done), 0);
});

const chatWorld = (kind = "member") => ({ ...world(kind), zad_agent_handoffs: [{ ...ask(), handoff_kind: "agent_ask" } as unknown as Row] });
const PART = chatDue([ask()], NAMES, NOW)[0].part, PART_LINE = happenedPartText(PART);

Deno.test("chat ask: the cron asks the one who said yes, one part a run, never a child", async () => {
  Deno.env.set("ZAD_FAMILY_MESH", "1");
  const tables = chatWorld();
  assertEquals(await cron(tables), [`b: ${PART_LINE}`]);
  assertEquals((await cron(tables)).length, 1); // the other part
  assertEquals(await cron(tables), []);
  assertEquals(await cron(chatWorld("child")), []);
});

async function chatReply(said: string, last: string) {
  const settled: AskRow["payload"][] = [], heard: string[] = [];
  const port = {
    lastSaid: () => Promise.resolve({ text: last }),
    happened: { mine: () => Promise.resolve({ parts: [], appts: [], asks: [ask()], timeZone: TZ, names: { a: "سارة", b: "نورة" } }), answer: () => Promise.resolve(false) },
    who: {
      sender: () => Promise.resolve({ alias: "نورة", familyId: "fam" }),
      partners: () => Promise.resolve([]),
    },
    withoutAccount: () => Promise.resolve([]),
    asks: {
      freeRows: () => Promise.resolve([ask()]),
      scope: () => Promise.resolve({ degraded: false, members: [{ id: "a", alias: "سارة" }, { id: "b", alias: "نورة" }] }),
      settle: (_id: string, _from: string, _to: string, payload: AskRow["payload"]) => (settled.push(payload), Promise.resolve(true)),
      notify: (to: string, _t: string, body: string) => (heard.push(`${to}: ${body}`), Promise.resolve()),
    },
  } as unknown as FamilyTurnPort;
  const out = await familyReport("b", said, port, NOW);
  return { out, settled, heard };
}

Deno.test("chat ask: «آه» closes that part only and the asker hears", async () => {
  const { out, settled, heard } = await chatReply("آه", inDialect(PART_LINE, "SA"));
  assertEquals(settled.map((p) => p.notes?.at(-1)?.parts), [[0]]);
  assert(heard.length === 1 && heard[0].startsWith("a: ") && heard[0].includes("خلصت") && heard[0].includes("السيارة"), heard[0]);
  assert(out?.whole && out.reply.startsWith("تمام، بلّغت سارة."), out?.reply);
});

Deno.test("chat ask: «لسه» leaves it open; «آه» after another question does nothing", async () => {
  const no = await chatReply("لسه", PART_LINE);
  assertEquals([no.settled, no.heard], [[], []]);
  assert(no.out!.reply.includes(`أبلّغ سارة: «${PART} لسه ماتمش»؟`), no.out!.reply);
  const other = await chatReply("آه", "تحب أضيف تمر؟");
  assertEquals([other.out, other.settled, other.heard], [null, [], []]);
});
