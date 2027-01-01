// The minds of one made-up family, joined (production exam, 26 Dec): كريم asks, هالة and مريم answer Zad in their own words, and
// كريم gets the answers. The relay, the ask and the turn are the real code; only the tables are in memory. No model is reachable.
import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert";
import type { FamilyPartner } from "../_shared/familyRelay.ts";
import { type AgentAskPort, type AskRow, execAnswerMemberAgent, freeAskTracker } from "./execAgentAsk.ts";
import { execFamilyRelay, type RelayPort } from "./execFamilyRelay.ts";
import { type FamilyTurnPort, askAfterClaim, familyQuestionTurn, newsOffer, newsOfferContext } from "./familyQuestionTurn.ts";
import { asksDayPlan } from "./specialists.ts";
import { FAMILY_MESH_FLAG } from "../_shared/familyAgentMesh.ts";
import { answerNews, changedAnswer, matchAnswer, mayAgreeToOffer, mayAgreeToTell, mayChangeAnswer, plain, PRIVATE, readYesToOffer, readYesToTell, shareable, verdictOf } from "./familyQuestion.ts";
import { inDialect } from "../_shared/gulfWording.ts";
import { wordNotice } from "../_shared/notifyWording.ts";
import { unbackedRelayClaim } from "./specialists.ts";

Deno.env.set("ZAD_FAMILY_MESH", "1");

const KARIM = "karim", HALA = "hala", MARYAM = "maryam", NADIA = "nadia", YOUSSEF = "youssef";
const NAMES: Record<string, string> = { [KARIM]: "كريم", [HALA]: "هالة", [MARYAM]: "مريم", [NADIA]: "ماما نادية", [YOUSSEF]: "يوسف" };
const NOW = Date.parse("2026-12-26T10:00:00Z"), MIN = 60_000, HOUR = 60 * MIN;
const ASK = "اسأل هالة ومريم مين فيهم تقدر تستنى الفني يوم الاتنين من ١٢ لـ٣";
const TELL = "قول لهالة الفني جاي يوم الاتنين من ١٢ لـ٣ تقدري تستنيه؟";
const HALA_SAYS = "مش هقدر أستنى الفني، مشغولة من ١٢ لـ٣";
const MARYAM_SAYS = "أقدر أستنى الفني بس من ١٢ ونص بعد الامتحان";

interface Said { text: string; at?: string }

/** The family's tables in memory. [allowed] = «who may see whose calendar», [people] = names at home with no account. */
function home(o: { allowed?: string[]; people?: Array<{ name: string; relation: string | null }>; calendar?: Record<string, string>; gone?: string[] } = {}) {
  const rows: Array<AskRow & { to_user_id: string }> = [];
  const chat: Array<{ from: string; text: string }> = [];
  const telegram: Array<{ to: string; text: string }> = [];
  const news: Array<{ to: string; title: string; body: string }> = [];
  const last = new Map<string, Said>();
  let now = NOW, reads = 0;
  const ids = Object.keys(NAMES).filter((id) => !o.gone?.includes(id));
  const partner = (id: string): FamilyPartner => ({
    userId: id, memberId: `m-${id}`, alias: NAMES[id], role: id === YOUSSEF ? "child" : "member", chatId: null,
    ...(id === NADIA ? { relation: "mother" } : {}),
  });
  const minor = (id: string) => id === YOUSSEF;
  const asks = {
    scope: () =>
      Promise.resolve({
        members: ids.map((id) => ({ id, alias: NAMES[id], minor: minor(id), guardian: !minor(id) && id !== NADIA, consent: true })),
        can: (id: string) => !!o.allowed?.includes(id),
        grants: () => false,
        degraded: false,
      }),
    household: (id: string) => {
      const members = ids.map((m) => ({ ...partner(m), familyId: "fam" }));
      return Promise.resolve({ sender: members.find((m) => m.userId === id)!, members });
    },
    facts: (id: string) =>
      Promise.resolve(o.calendar?.[id] ? [{ note: o.calendar[id], source: "مواعيده", at: new Date(now).toISOString() }] : []),
    insert: (row: Record<string, unknown>) => {
      rows.push({ id: `r${rows.length + 1}`, created_at: new Date(now).toISOString(), ...row } as unknown as AskRow & { to_user_id: string });
      return Promise.resolve(null);
    },
    get: (id: string, userId: string) => Promise.resolve(rows.find((r) => r.id === id && r.to_user_id === userId) ?? null),
    settle: (id: string, from: string, to: string, payload: Record<string, unknown>) => {
      const row = rows.find((r) => r.id === id && r.status === from);
      if (row) Object.assign(row, { status: to, payload, done_at: new Date(now).toISOString() });
      return Promise.resolve(!!row);
    },
    notify: (to: string, title: string, body: string) => (news.push({ to, title, body }), Promise.resolve()),
    quiet: () => Promise.resolve(false),
    freeRows: (side: "from_user_id" | "to_user_id", id: string) => {
      reads++;
      const live = (r: AskRow) => now - Date.parse(r.status === "done" ? r.done_at! : r.created_at) <= 48 * HOUR;
      return Promise.resolve(rows.filter((r) => r[side] === id && r.payload.free && live(r)).reverse());
    },
  } as unknown as AgentAskPort;
  const relayPort = (me: string): RelayPort => ({
    sender: () => Promise.resolve({ memberId: `m-${me}`, familyId: "fam", alias: NAMES[me] }),
    partners: () => (reads++, Promise.resolve(ids.filter((id) => id !== me).map(partner))),
    pantryGranted: () => Promise.resolve(false),
    pantryRows: () => Promise.resolve([]),
    dailyCount: () => Promise.resolve(0),
    homeMemberIds: () => Promise.resolve(ids.map((id) => `m-${id}`)),
    insertPrivate: () => Promise.resolve(null),
    insertMessage: (r) => (chat.push({ from: me, text: r.message }), Promise.resolve(null)),
    sendTelegram: (to, text) => (telegram.push({ to: String(to), text }), Promise.resolve()),
    track: freeAskTracker(asks, () => now),
  });
  const port = (me: string): FamilyTurnPort => ({
    relay: async (to, text) => await execFamilyRelay("relay_to_partner", me, { to, text }, relayPort(me), now) ?? "",
    who: relayPort(me),
    withoutAccount: () => (reads++, Promise.resolve(o.people ?? [])),
    asks,
    lastSaid: () => (reads++, Promise.resolve(last.get(me) ?? null)),
  });
  /** One message to Zad, as index.ts hands it over. null = the model takes it. */
  const say = async (me: string, said: string, quoted: string | null = null) => {
    const open = rows.filter((r) => r.to_user_id === me && r.status === "delivered" && r.payload.free && now - Date.parse(r.created_at) <= 48 * HOUR).reverse();
    reads = 0;
    const turn = await familyQuestionTurn(me, { said, last: last.get(me)?.text ?? "", quoted, open }, port(me), now);
    if (turn) last.set(me, { text: turn.reply, at: new Date(now).toISOString() });
    now += MIN;
    return turn?.reply ?? null;
  };
  return {
    rows, chat, telegram, news, last, say, port, asks,
    later: (ms: number) => (now += ms),
    now: () => now,
    reads: () => reads,
    open: (id: string) => rows.filter((r) => r.to_user_id === id && r.status === "delivered").length,
  };
}

// ── The five sentences of the exam, in order ─────────────────────────────────────────────────────────────────────────

Deno.test("1: «اسأل هالة ومريم…» goes out once, in the asker's words, and stays open for both", async () => {
  const h = home();
  const reply = await h.say(KARIM, ASK);
  assertEquals(h.chat, [{ from: KARIM, text: "مين فيكم تقدر تستنى الفني يوم الاتنين من ١٢ لـ٣؟" }]);
  assertEquals(h.rows.map((r) => [r.from_user_id, r.to_user_id, r.status, r.payload.free, r.payload.question]), [
    [KARIM, HALA, "delivered", true, h.chat[0].text], [KARIM, MARYAM, "delivered", true, h.chat[0].text],
  ]);
  assertStringIncludes(reply!, "سألت هالة ومريم: «مين فيكم تقدر تستنى الفني يوم الاتنين من ١٢ لـ٣؟»");
  assertEquals(h.news, [], "the relative is told by the chat message itself, never twice");
});

Deno.test("2: «قول لهالة … تقدري تستنيه؟» is sent as said and stays open", async () => {
  const h = home();
  assertStringIncludes((await h.say(KARIM, TELL))!, "سألت هالة: «الفني جاي يوم الاتنين من ١٢ لـ٣ تقدري تستنيه؟»");
  assertEquals(h.chat.map((m) => m.text), ["الفني جاي يوم الاتنين من ١٢ لـ٣ تقدري تستنيه؟"]);
  assertEquals([h.open(HALA), h.open(MARYAM)], [1, 0]);
});

Deno.test("3 and 4: each answer reaches the asker in its own words, and «ردوا عليك؟» lists them", async () => {
  const h = home();
  await h.say(KARIM, ASK);
  await h.say(KARIM, TELL);
  await h.say(KARIM, "وقول لمريم الفني جاي يوم الاتنين من ١٢ لـ٣ تقدري تستنيه؟");
  assertEquals(h.rows.length, 4);

  const hala = await h.say(HALA, HALA_SAYS);
  assertStringIncludes(hala!, "وصّلت ردك لكريم");
  assertEquals(h.open(HALA), 0, "one answer settles the same matter asked twice");
  assertEquals(h.news.map((n) => n.to), [KARIM]);
  assertStringIncludes(h.news[0].title, "هالة");
  assertStringIncludes(h.news[0].body, `«${HALA_SAYS}»`);
  assertStringIncludes(h.news[0].body, "باقي رد مريم");
  assertStringIncludes((await h.say(KARIM, "ردوا عليك؟"))!, "لسه مفيش رد من مريم");

  assertStringIncludes((await h.say(MARYAM, MARYAM_SAYS))!, "وصّلت ردك لكريم");
  assertEquals(h.news.length, 2);
  for (const line of [`هالة: «${HALA_SAYS}»`, `مريم: «${MARYAM_SAYS}»`]) assertStringIncludes(h.news[1].body, line);

  const back = await h.say(KARIM, "هالة ومريم ردوا عليك؟ مين هيستنى الفني؟");
  for (const line of [`هالة: «${HALA_SAYS}»`, `مريم: «${MARYAM_SAYS}»`]) assertStringIncludes(back!, line);
  assert(!back!.includes("لسه مفيش رد"), back!);
  assertEquals(h.chat.length, 3, "the answers are never put in the family chat");
});

Deno.test("5: nobody's free time is guessed: an offer to ask, and «آه» sends it", async () => {
  const h = home();
  const offer = await h.say(KARIM, "هالة فاضية يوم الأربعاء الساعة ١ الضهر؟");
  assertStringIncludes(offer!, "أسأل هالة: «فاضية يوم الأربعاء الساعة ١ الضهر؟»؟");
  assertEquals(h.chat, []);
  assertStringIncludes((await h.say(KARIM, "آه"))!, "سألت هالة");
  assertEquals(h.chat.map((m) => m.text), ["فاضية يوم الأربعاء الساعة ١ الضهر؟"]);
  assertEquals(h.open(HALA), 1);

  const who = home();
  const all = await who.say(KARIM, "طيب مين فينا هيبقى في البيت يوم الاتنين يستنى الفني؟");
  assertStringIncludes(all!, "أسأل هالة ومريم وماما نادية: «مين فيكم هيبقى في البيت يوم الاتنين يستنى الفني؟»؟");
  await who.say(KARIM, "أيوه اسألهم");
  assertEquals(who.rows.map((r) => r.to_user_id), [HALA, MARYAM, NADIA]);
});

Deno.test("5, after they answered: «مين فينا…» on the same matter is answered with their words", async () => {
  const h = home();
  await h.say(KARIM, ASK);
  await h.say(HALA, HALA_SAYS);
  await h.say(MARYAM, MARYAM_SAYS);
  const reply = await h.say(KARIM, "طيب مين فينا هيبقى في البيت يوم الاتنين يستنى الفني؟");
  for (const line of [`هالة: «${HALA_SAYS}»`, `مريم: «${MARYAM_SAYS}»`]) assertStringIncludes(reply!, line);
});

// ── What is an answer, and what is not ───────────────────────────────────────────────────────────────────────────────

Deno.test("while a question waits, an order or a new question to Zad stays with Zad", async () => {
  const h = home();
  await h.say(KARIM, ASK);
  for (
    const said of [
      "سجل ٥٠ جنيه قهوة", "اه سجل ٥٠ جنيه قهوة", "قهوة ٥٠ جنيه", "فكرني أستنى الفني يوم الاتنين الساعة ١٢", "ضيف ميعاد الفني يوم الاتنين",
      "الفني جاي الساعة كام؟", "هو الفني هيستنى لحد امتى؟", "ممكن تفكرني بالفني يوم الاتنين", "المتاح معايا كام؟", "عايزة أعمل كيكة",
      "مش هقدر أدفع القسط الشهر ده", "تمام هنام دلوقتي", "شكرا", "ممكن تحجزيلي ميعاد عند الدكتور",
    ]
  ) assertEquals(await h.say(HALA, said), null, said);
  assertEquals([h.open(HALA), h.news.length], [1, 0]);
});

Deno.test("the ways people answer", async () => {
  for (
    const said of [
      HALA_SAYS, MARYAM_SAYS, "اه هستناه", "أنا هستنى الفني", "لا مش هقدر يوم الاتنين", "أيوه", "تمام", "مشغولة", "لا، عندي امتحان",
      "مش هقدر عشان مسافرة", "أقدر أستنى الفني من ١٢ ونص، ينفع؟", "قول لكريم إني مش هقدر أستنى الفني", "قوله مش هقدر أستنى الفني",
    ]
  ) {
    const h = home();
    await h.say(KARIM, ASK);
    // A no with its reason: the no goes, the reason stays, and the person is told so.
    const reason = /عندي امتحان|مسافرة/.exec(said)?.[0];
    assertStringIncludes(await h.say(HALA, said) ?? "(الموديل)", reason ? "بس، والسبب ماقلتوش" : "وصّلت ردك لكريم", said);
    assertEquals(h.news.map((n) => n.to), [KARIM], said);
    if (reason) assert(!h.news[0].body.includes(reason), said);
  }
});

Deno.test("the reason of a no stays with its owner; when, who instead, and a yes go on", () => {
  const names = ["أم يوسف", "خالو طارق", "تيتة سعاد", "مريم", "كريم"];
  const goes = (question: string, said: string, told = false) => shareable(said, { question, names, told });
  const WAIT = "تقدر تستنى الفني يوم الاتنين من ١٢ لـ٣؟", TAKE = "تقدر توصل تيتة المعمل بكرة قبل ١٢؟";
  for (
    const [question, said, passes] of [
      // Marked private, or a sensitive matter: the verdict and its hours.
      ["تستقبل فني البوتاجاز الساعة ٤ ونص؟", "بصراحة مش هقدر أكون في البيت قبل ٤ ونص عشان عندي جلسة مع دكتور نفسي الساعة ٣ ونص ومش عايز حد في البيت يعرف ابدا", "لا، قبل ٤ ونص"],
      ["تقدر تاخد حمودي وتودي ميرة قبل ٤؟", "السموحة اماية والله ما اروم اطلع من الدوام اليوم عندي تحقيق ويا المدير على تاخير امس وما ابا حد من البيت يدري عن السالفة", "لا، اليوم"],
      // Two matters in one question are two answers.
      [
        "يسلف سلمى لابه النهارده ولو فاضي يروح البنك بدل أبو يوسف", "هسلفها اللاب بتاعي الساعة ٤ ونص بس مقدرش أروح البنك خالص عشان عليا قضية قرض وبلاش أم يوسف تعرف الموضوع ده",
        "هسلفها اللاب بتاعي الساعة ٤ ونص بس مقدرش أروح البنك خالص",
      ],
      // Nothing in the words says private, and it still is theirs to tell.
      [WAIT, "لا، عندي امتحان", "لا"],
      [WAIT, "مش هقدر عشان رايحة أعمل تحاليل", "مش هقدر"],
      [WAIT, "عندي امتحان الاتنين فمش هعرف أستناه", "مش هعرف أستناه"],
      [WAIT, "مش هقدر، عندي مقابلة شغل من ١١ لـ ٢", "مش هقدر، عندي حاجة من ١١ لـ ٢"],
      [TAKE, "العربية عطلت مني عند الكوبري ومش هقدر أوصل تيتة", "مش هقدر أوصل تيتة"],
      [TAKE, "ما أقدر، طالع لي دوام إضافي", "ما أقدر"],
      [TAKE, "أيوه هوصلها بس عندي شغل لحد ٣", "أيوه هوصلها، عندي حاجة لحد ٣"],
      [TAKE, "مش هقدر أسيب المكتب غير بعد ١٢", "مش هقدر غير بعد ١٢"],
    ]
  ) assertEquals(goes(question, said), { text: passes, kept: true }, said);
  for (
    const [question, said] of [
      [WAIT, "مش هقدر الاتنين، أقدر الحد"], [WAIT, "لا، خلي مريم تستناه"], [WAIT, "أيوه، بس قوليله ييجي قبل ٢"], [TAKE, "أيوه وهاخد عربية كريم"],
      [TAKE, "مش هقدر غير بعد ١٢"], ["فاضل سكر؟", "لا، الكيس خلص امبارح وإحنا بنعمل الكيك"], ["عايزة إيه من السوق؟", "مش عايزة حاجة غير طماطم"],
    ]
  ) assertEquals(goes(question, said), { text: said, kept: false }, said);
  // «قول لكريم إن عندي امتحان»: their own order lets it go.
  assertEquals(goes(WAIT, "مش هقدر، عندي امتحان", true), { text: "مش هقدر، عندي امتحان", kept: false });
});

Deno.test("yes, no and not sure, in the words people use", () => {
  for (const s of ["مش مشغولة النهارده", "مو مشغول اليوم", "مش صعب هجيبه", "لا مفيش مانع", "لا عادي هروح", "لا متقلقش هجيبه", "ما في مانع", "لا خلاص هعدي عليه", "إن شاء الله", "فالك طيب", "من عيوني"]) {
    assertEquals(verdictOf(s), "yes", s);
  }
  for (const s of [
    "ما أروم اليوم", "ماقدر اليوم", "ما يمديني", "مب فاضي", "صعبة عليا", "هكون في الشغل لحد ٥", "لا خلاص", "لا هروح الدكتور",
    "ما ينفع", "مش ينفع", "ما ينفعش قبل خمسة", "مش متاح", "مو متفرغة اليوم", "موب فاضي", "ماني فاضي", "مبقدر", "مش ممكن", "آسفة والله",
  ]) assertEquals(verdictOf(s), "no", s);
  for (const s of ["معنديش مشكلة", "ما عندي مانع أروح", "موب مشكلة", "اقدر بس مش قبل ٥"]) assertEquals(verdictOf(s), "yes", s);
  assertEquals(verdictOf("آسف على التأخير، هجيبه حالا"), null);
  for (const s of ["صعب شوية بس هحاول", "مش أكيد", "مادري والله", "ما عندي دوام اليوم"]) assertEquals(verdictOf(s), null, s);
});

Deno.test("a bare «آه» belongs to what Zad asked last, not to the relative", async () => {
  const h = home();
  await h.say(KARIM, ASK);
  h.last.set(HALA, { text: "تحبي أضيف لبن للقايمة؟", at: new Date(h.now()).toISOString() });
  assertEquals(await h.say(HALA, "آه"), null);
  assertEquals(h.news, []);
  // The question itself in front of them (a Telegram reply to it) settles the doubt.
  assertStringIncludes((await h.say(HALA, "آه", "كريم: مين فيكم تقدر تستنى الفني يوم الاتنين من ١٢ لـ٣؟"))!, "وصّلت ردك لكريم");
});

Deno.test("two open questions: the words choose, else the newest", async () => {
  const h = home();
  await h.say(KARIM, TELL);
  await h.say(NADIA, "اسألي هالة هتجيب الدوا من الصيدلية ولا لأ");
  await h.say(HALA, "لا مش هقدر أستنى الفني");
  assertEquals(h.news.map((n) => n.to), [KARIM]);
  assertEquals(h.open(HALA), 1);
  await h.say(NADIA, "اسألي هالة تقدر تكلم المدرسة بكرة");
  await h.say(HALA, "اه");
  assertEquals(h.news.map((n) => n.to), [KARIM, NADIA]);
  assertStringIncludes(h.news[1].body, "المدرسة");
  // The same question on another day is another question.
  const days = home();
  await days.say(KARIM, "اسأل هالة تقدر تستنى الفني يوم الاتنين");
  await days.say(KARIM, "اسأل هالة تقدر تستنى الفني يوم الخميس");
  await days.say(HALA, "أقدر أستنى الفني يوم الاتنين");
  assertEquals(days.rows.map((r) => r.status), ["done", "delivered"]);
});

Deno.test("a question nobody answered in two days is closed for both sides", async () => {
  const h = home();
  await h.say(KARIM, ASK);
  h.later(49 * HOUR);
  assertEquals(await h.say(HALA, HALA_SAYS), null);
  assertEquals(await h.say(KARIM, "ردوا عليك؟"), null);
  assertEquals(h.news, []);
});

Deno.test("Zad's own question of a moment ago keeps its answer, also when it is about the same day or thing", async () => {
  for (
    const [zad, said] of [
      ["أحجزلك الدكتور يوم الاتنين؟", "لا مش هقدر يوم الاتنين"], ["تحبي أنقل ميعاد الفني؟", "لا سيب ميعاد الفني"], ["أفكرك الساعة كام؟", "الساعة ٨"],
    ]
  ) {
    const h = home();
    await h.say(KARIM, ASK);
    h.last.set(HALA, { text: zad, at: new Date(h.now()).toISOString() });
    assertEquals(await h.say(HALA, said), null, said);
    assertEquals(h.news, [], said);
  }
  // It asked about milk; the answer names the technician.
  const h = home();
  await h.say(KARIM, ASK);
  h.last.set(HALA, { text: "تحبي أضيف لبن للقايمة؟", at: new Date(h.now()).toISOString() });
  assertStringIncludes((await h.say(HALA, "اه هستنى الفني"))!, "وصّلت ردك لكريم");
});

Deno.test("a time alone answers «امتى»", async () => {
  const h = home();
  await h.say(KARIM, "اسأل ماما هترجع امتى وقولي ردها");
  assertEquals(h.chat.map((m) => m.text), ["هترجع امتى؟"]);
  assertStringIncludes((await h.say(NADIA, "على ٨ كده"))!, "وصّلت ردك لكريم");
  assertEquals(await h.say(KARIM, "الدكتور قال إيه؟"), null, "not about what she was asked");
});

Deno.test("two orders in one message: each person reads their own", async () => {
  for (const said of ["اسأل هالة تقدر تستنى الفني وقولي لمريم تجيب عيش", "اسأل هالة تقدر تستنى الفني وقول لمريم تجيب عيش"]) {
    const h = home();
    assertEquals(await h.say(KARIM, said), "سألت هالة: «تقدري تستني الفني؟».\nسألت مريم: «تقدري تجيبي عيش؟».\nهقولك أول ما يوصل رد.", said);
    assertEquals(h.chat.map((m) => m.text), ["تقدري تستني الفني؟", "تقدري تجيبي عيش؟"]);
    assertEquals([h.open(HALA), h.open(MARYAM), h.open(NADIA)], [1, 1, 0]);
  }
  const h = home();
  assertEquals(await h.say(KARIM, "اسأل هالة وسمير مين فيهم فاضي بكرة"), null, "nobody at home is called سمير");
  assertEquals(h.chat, []);
});

Deno.test("money in hand goes to nobody, and each answer comes back to the one who asked", async () => {
  const h = home();
  await h.say(KARIM, "معايا ٢٢٠٠ جنيه في الدرج واسأل هالة تودي ماما نادية الأشعة الساعة ١٢ وشوف مريم تستقبل فني البوتاجاز الساعة ٤ ونص");
  assertEquals(h.chat.map((m) => m.text), ["تقدري تودي ماما نادية الأشعة الساعة ١٢؟", "تقدري تستقبلي فني البوتاجاز الساعة ٤ ونص؟"]);
  assertStringIncludes((await h.say(MARYAM, "اه هكون موجودة"))!, "وصّلت ردك لكريم");
  assertEquals([h.open(HALA), h.open(MARYAM)], [1, 0], "one answer closes one question");
  assertEquals(h.news.map((n) => n.to), [KARIM]);
});

Deno.test("with something else in the message the model reads it all, and the orders still go when it claims them", async () => {
  const h = home(), said = "صرفت ٥٠ على الخضار واسأل هالة تجيب العيال وقول لمريم تسخن الأكل";
  assertEquals(await h.say(KARIM, said), null);
  assertEquals(h.chat, []);
  const turn = await askAfterClaim(KARIM, said, h.port(KARIM));
  assertEquals(h.chat.map((m) => m.text), ["تقدري تجيبي العيال؟", "تقدري تسخني الأكل؟"]);
  assertEquals(turn!.executed.map((e) => e.tool), ["relay_to_partner", "relay_to_partner"]);
});

Deno.test("one of the two has no account: it is said, and the other is still asked", async () => {
  const h = home({ people: [{ name: "سعاد", relation: "عمة" }] });
  const reply = await h.say(KARIM, "قول لهالة تجيب عيش وقول لسعاد تعمل الشاي");
  assertEquals(h.chat.map((m) => m.text), ["تقدري تجيبي عيش؟"]);
  assertStringIncludes(reply!, "اسم «سعاد» مالوش حساب على زاد");
});

Deno.test("a Gulf customer's order is in Gulf words, and their dialect is read only when there is one", async () => {
  const h = home();
  let read = 0;
  const turn = (said: string) =>
    familyQuestionTurn(KARIM, { said, last: "", quoted: null, open: [], gulf: () => (read++, Promise.resolve(true)) }, h.port(KARIM), h.now());
  for (const said of ["وش صار على الثلاجة", "صرفت ٥٠ ريال قهوة", "خلي المصروف ٥٠"]) assertEquals(await turn(said), null, said);
  assertEquals(read, 0);
  await turn("قول لهالة تجيب التمر وشوف مريم تكلم فني المكيف");
  assertEquals(h.chat.map((m) => m.text), ["تقدرين تجيبين التمر؟", "تقدرين تكلمين فني المكيف؟"]);
  assertEquals(read, 1);
});

Deno.test("what she can eat, and who is home now, are not questions about her time", async () => {
  const h = home();
  for (const said of ["هالة تقدر تاكل بيض؟", "هالة في البيت؟", "هالة موجودة؟", "مين يقدر يشوف مصاريفي في البيت؟", "حد يقدر يوصل للتطبيق من بره؟"]) {
    assertEquals(await h.say(KARIM, said), null, said);
  }
});

// ── What may be passed on ────────────────────────────────────────────────────────────────────────────────────────────

Deno.test("a private reason stays: only the yes or no and the hours go, and the person is told", async () => {
  for (
    const [said, passed, reason] of [
      ["مش هقدر أستنى الفني من ١٢ لـ٣، عندي جلسة علاج نفسي", "لا، من ١٢ لـ٣", "نفسي"],
      ["مش هقدر أستنى الفني، رايحة مقابلة شغل ماتقولش لحد", "لا", "مقابلة"],
      ["أقدر أستنى الفني بعد ١ الضهر، ده سر بيني وبينك إني واخدة أجازة", "أيوه، بعد ١ الضهر", "أجازة"],
      ["مش فاضية يوم الاتنين أستنى الفني، محدش يعرف إني حامل", "لا، يوم الاتنين", "حامل"],
    ]
  ) {
    const h = home();
    await h.say(KARIM, ASK);
    const reply = await h.say(HALA, said);
    assertStringIncludes(reply!, `«${passed}» بس`);
    assertStringIncludes(reply!, "السبب ماقلتوش");
    // Not in the notification, not in the row (the asker may read it), not in the chat.
    const seen = JSON.stringify([h.news, h.rows, h.chat, h.telegram]);
    assert(!seen.includes(reason), `${said} → ${seen}`);
    assertStringIncludes(h.news[0].body, `«${passed}»`);
    assertStringIncludes((await h.say(KARIM, "هالة قالت إيه؟"))!, `هالة: «${passed}»`);
  }
  // No yes and no no in it: nothing is passed on, the model asks.
  assertEquals(shareable("عندي جلسة علاج نفسي"), { text: null, kept: true });
});

Deno.test("an answer goes to the one who asked and to nobody else", async () => {
  const h = home();
  await h.say(KARIM, ASK);
  await h.say(HALA, HALA_SAYS);
  assertEquals([...new Set(h.news.map((n) => n.to))], [KARIM]);
  assertEquals(h.chat.length, 1);
  // Maryam asked nothing, so she is told nothing.
  assertEquals(await h.say(MARYAM, "هالة قالت إيه؟"), null);
});

// ── «ردوا عليك؟» ─────────────────────────────────────────────────────────────────────────────────────────────────────

Deno.test("who answered and who did not, and nothing invented when nobody was asked", async () => {
  const h = home();
  for (const said of ["ردوا عليك؟", "مين رد؟", "هالة قالت إيه؟", "حد رد عليا؟"]) assertEquals(await h.say(KARIM, said), null, said);
  await h.say(KARIM, ASK);
  for (const said of ["ردوا عليك؟", "مين رد؟", "حد رد عليا؟", "فيه رد؟"]) {
    assertStringIncludes((await h.say(KARIM, said))!, "لسه مفيش رد من هالة ومريم", said);
  }
  await h.say(HALA, HALA_SAYS);
  assertEquals(await h.say(KARIM, "هالة قالت إيه؟"), `هالة: «${HALA_SAYS}»`);
  assertStringIncludes((await h.say(KARIM, "مريم ردت؟"))!, "لسه مفيش رد من مريم");
  // Not about them.
  for (const said of ["البنك رد عليا", "ماما ردت عليا الحمد لله"]) assertEquals(await h.say(KARIM, said), null, said);
});

// ── Who may be asked ─────────────────────────────────────────────────────────────────────────────────────────────────

Deno.test("a relative with no account is said to have none, and the others are still asked", async () => {
  const people = [{ name: "عم سيد", relation: "uncle" }, { name: "تيتا", relation: "grandmother" }];
  const alone = home({ people });
  assertStringIncludes((await alone.say(KARIM, "اسأل عم سيد يقدر يستنى الفني يوم الاتنين"))!, "اسم «عم سيد» مالوش حساب على زاد");
  assertEquals([alone.chat.length, alone.rows.length], [0, 0]);

  const both = home({ people });
  const reply = await both.say(KARIM, "اسأل هالة وتيتا مين فيهم تقدر تستنى الفني يوم الاتنين");
  assertStringIncludes(reply!, "سألت هالة: «مين فيكم تقدر تستنى الفني يوم الاتنين؟»");
  assertStringIncludes(reply!, "اسم «تيتا» مالوش حساب على زاد");
  assertEquals(both.rows.map((r) => r.to_user_id), [HALA]);

  const free = home({ people });
  assertStringIncludes((await free.say(KARIM, "تيتا فاضية يوم الأربعاء؟"))!, "اسم «تيتا» مالوش حساب على زاد");
});

Deno.test("a child answers an adult; a child's own question to an adult stays a plain message", async () => {
  const h = home();
  await h.say(KARIM, "اسأل يوسف خلص الواجب ولا لأ");
  assertStringIncludes((await h.say(YOUSSEF, "اه خلصت الواجب"))!, "وصّلت ردك لكريم");
  assertEquals(h.news.map((n) => n.to), [KARIM]);

  const kid = home();
  const reply = await kid.say(YOUSSEF, "اسأل ماما تقدر توديني النادي بكرة");
  assertEquals([kid.chat.length, kid.rows.length], [1, 0], "sent as today, and nobody's words are owed to a child");
  assert(!reply!.includes("هقولك"), reply!);
  const free = await kid.say(YOUSSEF, "هالة فاضية يوم الأربعاء؟");
  assert(!free!.includes("أسأل هالة"), free!);
});

Deno.test("the whole family, a kin word, and one who can't be told apart", async () => {
  const h = home();
  await h.say(KARIM, "اسأل العيلة مين فيهم فاضي يوم الجمعة");
  assertEquals(h.chat.map((m) => m.text), ["مين فيكم فاضي يوم الجمعة؟"]);
  assertEquals(h.rows.length, 4);
  const kin = home();
  assertStringIncludes((await kin.say(KARIM, "اسأل ماما هترجع امتى"))!, "سألت ماما: «هترجع امتى؟»");
  assertEquals(kin.rows.map((r) => r.to_user_id), [NADIA]);
  // «بابا» is nobody here: said, not guessed.
  assertStringIncludes((await kin.say(KARIM, "اسأل بابا هيرجع امتى"))!, "مااتبعتتش");
});

Deno.test("what the system leaves to the model", async () => {
  const h = home();
  for (
    const said of [
      "اسأل عقل ماما عن مواعيدها بكرة", "اسأل هالة", "اسأل هالة عن الفاتورة", "شوف الجو بكرة", "قول لهالة إني هتأخر",
      "التلاجة فاضية؟", "أنا فاضي يوم الأربعاء؟", "مين كسب الماتش يوم الجمعة؟", "كلم هالة وقولها الفني جاي", "اسأل البنك عن الرصيد",
      "اسأل هالة تقدر تستنى الفني وسجل ٥٠ جنيه قهوة", "يوسف فاضي بكرة؟",
    ]
  ) assertEquals(await h.say(KARIM, said), null, said);
  assertEquals([h.chat.length, h.rows.length], [0, 0]);
});

Deno.test("a calendar the relative opened is still answered at once, with what is written in it", async () => {
  const h = home({ allowed: [HALA], calendar: { [HALA]: "ميعاد السنان يوم 27/12 الساعة 13:00" } });
  const reply = await h.say(KARIM, "هالة فاضية بكرة؟");
  assertStringIncludes(reply!, "ميعاد السنان يوم 27/12 الساعة 13:00");
  assertEquals(h.open(HALA), 0);
  // Allowed, with nothing written, is not «free».
  const empty = home({ allowed: [HALA] });
  assertStringIncludes((await empty.say(KARIM, "هالة فاضية بكرة؟"))!, "أسأل هالة");
});

// ── The model's own path ─────────────────────────────────────────────────────────────────────────────────────────────

Deno.test("a question the model relays stays open too, and is not notified twice", async () => {
  const h = home();
  const result = await h.port(KARIM).relay("هالة، مريم", "الفني جاي يوم الاتنين، مين فيهم تقدر تستناه؟");
  assert(result.startsWith("sent"), result);
  assertEquals(h.chat.map((m) => m.text), ["الفني جاي يوم الاتنين، مين فيكم تقدر تستناه؟"]);
  assertEquals([h.rows.length, h.news.length], [2, 0]);
  await h.port(KARIM).relay("هالة", "هتأخر نص ساعة");
  assertEquals(h.rows.length, 2, "a message is not a question");
});

Deno.test("when the model takes the answer, only the person's own words pass", async () => {
  const h = home();
  await h.say(KARIM, ASK);
  const id = h.rows[0].id;
  const said = "عندي امتحان الاتنين فمش هعرف أستناه وسجلي ٥٠ جنيه قهوة";
  assert((await execAnswerMemberAgent(HALA, { handoff_id: id, reply: "هالة موافقة تستنى الفني" }, h.asks, h.now(), said)).startsWith("unclear"));
  assertEquals(h.open(HALA), 1);
  assert((await execAnswerMemberAgent(HALA, { handoff_id: id, reply: "عندي امتحان الاتنين فمش هعرف أستناه" }, h.asks, h.now(), said)).startsWith("done"));
  assertStringIncludes(h.news[0].body, "«مش هعرف أستناه»");
  assert(!/قهوة|امتحان/.test(h.news[0].body));
});

Deno.test("a claim that they were asked, with no message sent, is caught and carried out", async () => {
  const claim = "هسأل هالة ومريم دلوقتي لو يقدروا يستنوا الفني يوم الاتنين من 12 للـ 3. هبعت لهم رسالة على زاد وهقولك ردهم أول ما يردوا.";
  const names = ["هالة", "مريم", "ماما نادية"];
  assert(unbackedRelayClaim("عايز حد يستنى الفني", claim, "", names));
  for (const said of ["بعت لهم رسالة وهيردوا عليك", "سألتهم وهقولك", "هبعتلهم حالاً", "هكلم هالة وأقولك"]) assert(unbackedRelayClaim("طيب", said, "", names), said);
  for (
    const said of ["تحب أسأل هالة؟", "ماسألتش هالة لسه", "لو تحب هسأل هالة", "هسأل عن السعر وأقولك", "هالة قالت إنها مشغولة", "مش هبعت لهم حاجة من غير ما تقول"]
  ) assert(!unbackedRelayClaim("طيب", said, "", names), said);

  // Its names are clear in the customer's own words: the question goes now, with what was said around it.
  const h = home();
  const turn = await askAfterClaim(KARIM, "الفني جاي يوم الاتنين من ١٢ لـ٣ فاسأل هالة ومريم مين فيهم تقدر تستناه", h.port(KARIM));
  assertStringIncludes(turn!.reply, "سألت هالة ومريم");
  assertEquals(h.chat.map((m) => m.text), ["الفني جاي يوم الاتنين من ١٢ لـ٣، مين فيكم تقدر تستناه؟"]);
  assertEquals(h.rows.length, 2);
  assertEquals(await askAfterClaim(KARIM, "عايز حد يستنى الفني", home().port(KARIM)), null);
});

Deno.test("«وتعمل الغدا» after «خلي هالة تجيب العيال» reaches her too, and nothing is called sent that was not", async () => {
  const h = home();
  await h.say(KARIM, "خلي هالة تجيب العيال");
  assertStringIncludes((await h.say(KARIM, "وتعمل الغدا"))!, "سألت هالة: «تقدري تعملي الغدا؟»");
  assertEquals(h.chat.map((m) => m.text), ["تقدري تجيبي العيال؟", "تقدري تعملي الغدا؟"]);
  assertEquals([h.rows.length, h.open(HALA)], [2, 2]);
  // With nobody asked just before, the model takes it, and it may not say that the words went.
  assertEquals(await home().say(KARIM, "وتعمل الغدا"), null);
  assert(unbackedRelayClaim("وتعمل الغدا", "وصلت لهالة: «وتعمل الغدا». هعرفك لما ترد عليا.", "", ["هالة"]));
  for (
    const reply of ["قصدك هالة تعمل الغدا؟", "تحب أبعت لهالة: «وتعمل الغدا»؟", "وصلت لهالة رسالتك الأولى: «تقدري تجيبي العيال؟»", "سجلت «الغدا» في القايمة."]
  ) assert(!unbackedRelayClaim("وتعمل الغدا", reply, "", []), reply);
});

Deno.test("a Gulf customer agrees to the reworded offer, and no one's words are reworded", async () => {
  const h = home();
  const offer = await h.say(KARIM, "هالة فاضية يوم الأربعاء الساعة ١ الضهر؟");
  h.last.set(KARIM, { text: inDialect(offer!, "SA", Object.values(NAMES)) });
  await h.say(KARIM, "إي");
  assertEquals(h.chat.map((m) => m.text), ["فاضية يوم الأربعاء الساعة ١ الضهر؟"]);
  await h.say(HALA, "مش فاضية دلوقتي");
  const news = answerNews(h.rows[0], h.rows);
  assertStringIncludes(wordNotice(news.body, "SA", news.typed), "«مش فاضية دلوقتي»");
  assertStringIncludes(wordNotice(news.body, "EN", news.typed), "To your question: «فاضية يوم الأربعاء الساعة ١ الضهر؟»");
});

Deno.test("the turn runs before the caps and the model, and the open questions are read beside the entitlements", async () => {
  const index = await Deno.readTextFile(new URL("index.ts", import.meta.url));
  const at = (piece: string) => (assert(index.includes(piece), piece), index.indexOf(piece));
  assert(at("await familyQuestionTurn(") < at("const fast = jokeTurn ? null : parseFastPath("));
  assert(at("await familyQuestionTurn(") < at("const overFreeQuota ="));
  assert(/Promise\.all\(\[\s*sb\.from\("zad_entitlements"\)[\s\S]{0,260}freeRows\("to_user_id"/.test(index));
});

// ── What it costs ────────────────────────────────────────────────────────────────────────────────────────────────────

Deno.test("with nothing waiting, an everyday turn reads nothing and calls no model", async () => {
  const h = home();
  for (const said of ["سجل ٥٠ جنيه قهوة", "المتاح كام؟", "شكرا", "ضيف لبن للقايمة", "اقترحلي أكلة", "مش هقدر أدفع القسط الشهر ده"]) {
    assertEquals(await h.say(KARIM, said), null, said);
    assertEquals(h.reads(), 0, said);
  }
  // A bare yes looks once at what Zad last sent: it may answer a line that he started (dayChange.ts).
  assertEquals(await h.say(KARIM, "آه"), null);
  assertEquals(h.reads(), 1);
  for (const file of ["familyQuestion.ts", "familyQuestionTurn.ts"]) {
    const source = await Deno.readTextFile(new URL(file, import.meta.url));
    assert(!/callModel|streamGemini|embedText/.test(source), `${file} reaches a model`);
  }
});

Deno.test("one message is matched the same way whatever its spelling", () => {
  const row = { id: "a", status: "delivered", from_user_id: KARIM, family_id: "fam", created_at: new Date(NOW).toISOString(), payload: { free: true, question: "تقدري تستني الفني يوم الاتنين؟", from_alias: "كريم" } };
  for (const said of ["مش هقدر استني الفنى", "مِش هَقدر أستنى الفني", "مش هقـدر أستنى الفنّي"]) assertEquals(matchAnswer(said, [row])?.sure, true, said);
  assertEquals(matchAnswer("كيلو لحمة بكام", [row]), null);
});

// ── News nobody asked for: an offer to tell, and nothing before «آه» ─────────────────────────────────────────────────

const NEWS = "مش هقدر أجيب هالة عشان عندي تحقيق مع المدير";
const offered = async (h: ReturnType<typeof home>, me: string, said: string) => {
  const offer = await newsOffer(me, said, h.port(me));
  if (offer) h.last.set(me, { text: offer, at: new Date(h.now()).toISOString() });
  return offer;
};

Deno.test("news: offered to an adult it is not about, sent on «آه» without the reason", async () => {
  const h = home();
  const offer = await offered(h, KARIM, NEWS);
  assertEquals(offer, "تحب أبلّغ مريم وماما نادية: «مش هقدر أجيب هالة»؟");
  assertEquals(h.chat, []);
  assertEquals(await h.say(KARIM, "آه"), "بلّغت مريم وماما نادية: «مش هقدر أجيب هالة».");
  assertEquals(h.chat.map((c) => c.text), ["مش هقدر أجيب هالة"]);
  assertEquals(h.rows.length, 0);
  assertEquals(JSON.stringify([h.chat, h.telegram, h.news]).includes("تحقيق"), false);
});

Deno.test("news: «لا» sends nothing, a child gets no offer, and a private word offers nothing", async () => {
  const h = home();
  await offered(h, KARIM, NEWS);
  assertEquals(await h.say(KARIM, "لا"), null);
  assertEquals(await offered(h, YOUSSEF, "مش هقدر أجيب هالة"), null);
  assertEquals(await offered(h, KARIM, "مش هقدر أجيب هالة وما ابا حد يدري"), null);
  assertEquals(h.chat, []);
});

Deno.test("private Gulf/Egyptian refusals with ليش/ليه match, change answer, and never leak the reason", () => {
  const open = {
    id: "g1", status: "delivered", from_user_id: KARIM, family_id: "fam", created_at: new Date(NOW).toISOString(),
    payload: { free: true, question: "تقدرين تودين جدتي حصة موعد المستشفى الساعة 4؟", from_alias: "كريم" },
  };
  const answered = { ...open, status: "done", payload: { ...open.payload, answer: "أبشر" } };
  const sa = "ما أقدر أودي جدتي حصة الموعد لأني تعبانة وعندي مراجعة خاصة، لا تعلم أحد ليش";
  const kw = "ما أروم أودي يدتي لولوة العيادة عشان عندي مشكلة بالدوام، ولا تعلم أحد ليش";
  const eg = "مش هقدر أودي تيتة نادية الكشف عشان عندي جلسة علاج نفسي، وما تقولش لحد ليه";
  const fresh = "ما يمديني أوصل خالتي المستشفى لأني مضغوطة بالعمل، ولا تعلمون أحد السبب";
  for (const s of [sa, kw, eg, fresh]) {
    assert(PRIVATE.test(plain(s)), s);
    assert(mayChangeAnswer(s), s);
    assertEquals(shareable(s, { question: open.payload.question }), { text: "لا", kept: true }, s);
  }
  assert(matchAnswer(sa, [open]) !== null);
  assert(matchAnswer(eg, [{ ...open, payload: { ...open.payload, question: "تقدري تودي تيتة نادية كشف العيون الساعة 5؟" } }]) !== null);
  assert(changedAnswer(kw, [{ ...answered, payload: { ...answered.payload, question: "تقدرين تودين يدتي لولوة العيادة الساعة 6؟" } }], "") !== null);
  assert(changedAnswer(fresh, [{ ...answered, payload: { ...answered.payload, question: "تقدرين توصلين خالتي المستشفى الساعة 5؟" } }], "") !== null);
  // Everyday sentences that must NOT trigger privacy, changed-answer, or answer matching.
  assert(!PRIVATE.test(plain("ما تعلمت أسوق سيارة للحين")));
  assertEquals(matchAnswer("ليه المصروف خلص بدري الشهر ده", [open]), null);
  assertEquals(matchAnswer("ما تعرف ليه الكهربا مش هتقدر تتدفع", [{ ...open, payload: { ...open.payload, question: "تقدر تدفع الكهربا؟" } }]), null);
  assert(!mayChangeAnswer("الرومانسية حلوة في الأفلام"));
});

// ── Handover in a news message becomes an offer to ask that person ──────────────────────────────────────────────────

const SAMI = "sami", SPEAKER = "mona", FAHD = "fahd";
function examHome() {
  const names: Record<string, string> = {
    [SPEAKER]: "منى", [KARIM]: "كريم", [SAMI]: "سامي", [NADIA]: "ماما", [YOUSSEF]: "يوسف", [FAHD]: "فهد",
  };
  const ids = Object.keys(names);
  const people = [{ name: "عم سيد", relation: "uncle" }];
  const rows: Array<AskRow & { to_user_id: string }> = [];
  const chat: Array<{ from: string; text: string }> = [];
  const news: Array<{ to: string; title: string; body: string }> = [];
  const last = new Map<string, Said>();
  const now = NOW;
  const partner = (id: string): FamilyPartner => ({
    userId: id, memberId: `m-${id}`, alias: names[id], role: id === YOUSSEF ? "child" : "member", chatId: null,
    ...(id === NADIA ? { relation: "mother" } : {}),
  });
  const minor = (id: string) => id === YOUSSEF;
  const asks = {
    scope: () =>
      Promise.resolve({
        members: ids.map((id) => ({ id, alias: names[id], minor: minor(id), guardian: !minor(id) && id !== NADIA, consent: true })),
        can: () => false,
        grants: () => false,
        degraded: false,
      }),
    household: (id: string) => {
      const members = ids.map((m) => ({ ...partner(m), familyId: "fam" }));
      return Promise.resolve({ sender: members.find((m) => m.userId === id)!, members });
    },
    facts: () => Promise.resolve([]),
    insert: (row: Record<string, unknown>) => {
      rows.push({ id: `r${rows.length + 1}`, created_at: new Date(now).toISOString(), ...row } as unknown as AskRow & { to_user_id: string });
      return Promise.resolve(null);
    },
    get: (id: string, userId: string) => Promise.resolve(rows.find((r) => r.id === id && r.to_user_id === userId) ?? null),
    settle: () => Promise.resolve(false),
    notify: (to: string, title: string, body: string) => (news.push({ to, title, body }), Promise.resolve()),
    quiet: () => Promise.resolve(false),
    freeRows: () => Promise.resolve([]),
  } as unknown as AgentAskPort;
  const relayPort = (me: string): RelayPort => ({
    sender: () => Promise.resolve({ memberId: `m-${me}`, familyId: "fam", alias: names[me] }),
    partners: () => Promise.resolve(ids.filter((id) => id !== me).map(partner)),
    pantryGranted: () => Promise.resolve(false),
    pantryRows: () => Promise.resolve([]),
    dailyCount: () => Promise.resolve(0),
    homeMemberIds: () => Promise.resolve(ids.map((id) => `m-${id}`)),
    insertPrivate: () => Promise.resolve(null),
    insertMessage: (r) => (chat.push({ from: me, text: r.message }), Promise.resolve(null)),
    sendTelegram: () => Promise.resolve(),
    track: freeAskTracker(asks, () => now),
  });
  const port = (me: string): FamilyTurnPort => ({
    relay: async (to, text) => await execFamilyRelay("relay_to_partner", me, { to, text }, relayPort(me), now) ?? "",
    who: relayPort(me),
    withoutAccount: () => Promise.resolve(people),
    asks,
    lastSaid: () => Promise.resolve(last.get(me) ?? null),
  });
  const say = async (me: string, said: string, gulf?: () => Promise<boolean>) => {
    const turn = await familyQuestionTurn(me, { said, last: last.get(me)?.text ?? "", quoted: null, open: [], gulf }, port(me), now);
    if (turn) last.set(me, { text: turn.reply, at: new Date(now).toISOString() });
    return turn?.reply ?? null;
  };
  const offer = async (me: string, said: string, gulf?: () => Promise<boolean>) => {
    const text = await newsOffer(me, said, port(me), gulf);
    if (text) last.set(me, { text, at: new Date(now).toISOString() });
    return text;
  };
  return { rows, chat, news, last, port, say, offer, names };
}

Deno.test("live exam: handover offers to ask كريم only, and «موافقة، ابعتلهم» sends an open ask row for كريم only", async () => {
  const h = examHome();
  const exam = "رتبلي يوم بكرة، أنا في الشغل لحد ٦ ومش هقدر أودي ماما للدكتور، كريم يوديها";
  assertEquals(await h.say(SPEAKER, exam), null);
  const offeredText = await h.offer(SPEAKER, exam);
  assertEquals(offeredText, "أسأل كريم: «تقدر تودي ماما للدكتور؟»؟");
  assertEquals(h.chat, []);
  assertEquals(h.rows, []);

  const reply = await h.say(SPEAKER, "موافقة، ابعتلهم");
  assertEquals(reply, "سألت كريم: «تقدر تودي ماما للدكتور؟». هقولك أول ما يوصل رد.");
  assertEquals(h.rows.length, 1);
  assertEquals(h.rows[0].to_user_id, KARIM);
  assertEquals(h.rows[0].status, "delivered");
  assertEquals(h.rows[0].payload.free, true);
  assertEquals(h.rows[0].payload.question, "تقدر تودي ماما للدكتور؟");
  assertEquals(h.rows.filter((r) => r.to_user_id === SAMI).length, 0);
  assertEquals(h.chat.map((c) => c.text), ["تقدر تودي ماما للدكتور؟"]);
});

Deno.test("newsOfferContext: handover gives the model speaker identity, unconfirmed status, and shared-schedule fact (fail-closed when unshared or errored)", async () => {
  const exam = "رتبلي يوم بكرة، أنا في الشغل لحد ٦ ومش هقدر أودي ماما للدكتور، كريم يوديها";
  const makePort = (
    karimShared: boolean,
    karimFacts: Array<{ note: string; source: string; at: string }> | "error",
  ): FamilyTurnPort => {
    const h = examHome();
    const base = h.port(SPEAKER);
    return {
      ...base,
      asks: {
        ...base.asks,
        scope: async (u, f) => {
          const s = await base.asks.scope(u, f);
          return { ...s, can: (id, domain) => domain === "schedule" ? id === SPEAKER || (karimShared && id === KARIM) : s.can(id, domain) };
        },
        facts: () => karimFacts === "error" ? Promise.reject(new Error("down")) : Promise.resolve(karimFacts),
      },
    };
  };

  // 1. Karim shared his schedule with no work/appointments -> block states Mona is speaker, Karim is not asked yet, and shared schedule is empty.
  const empty = await newsOfferContext(SPEAKER, exam, makePort(true, []));
  assertEquals(empty?.offer, "أسأل كريم: «تقدر تودي ماما للدكتور؟»؟");
  assert(empty?.block.includes("اللي بيكلمك هو منى"));
  assert(empty?.block.includes("كريم لسه ماتسألش ولا وافق"));
  assert(empty?.block.includes("مواعيد كريم المشتركة مفيهاش حاجة مسجلة"));

  // 2. Karim shared his schedule with sensitive/surprise notes + normal note -> only normal note appears.
  const filtered = await newsOfferContext(SPEAKER, exam, makePort(true, [
    { note: "عنده علاج نفسي يوم 27/12 الساعة 10:00", source: "مواعيده", at: "" },
    { note: "مفاجأة عيد ميلاد يوم 27/12 الساعة 18:00", source: "مواعيده", at: "" },
    { note: "اجتماع الشغل يوم 27/12 الساعة 14:00", source: "مواعيده", at: "" },
  ]));
  assert(filtered?.block.includes("اجتماع الشغل يوم 27/12 الساعة 14:00"));
  assertEquals(filtered?.block.includes("نفسي"), false);
  assertEquals(filtered?.block.includes("مفاجأة"), false);

  // 3. Karim did NOT share his schedule -> fail-closed wording, secret note absent.
  const unshared = await newsOfferContext(SPEAKER, exam, makePort(false, [{ note: "شغل سري", source: "مواعيده", at: "" }]));
  assert(unshared?.block.includes("جدول كريم خاص ومش متشارك"));
  assertEquals(unshared?.block.includes("شغل سري"), false);

  // 4. Shared schedule read failed -> fail-closed wording, never claims empty.
  const errored = await newsOfferContext(SPEAKER, exam, makePort(true, "error"));
  assert(errored?.block.includes("جدول كريم ماتقراش دلوقتي"));
  assertEquals(errored?.block.includes("مفيهاش حاجة مسجلة"), false);
});

Deno.test("agreement send-words work for both ask offers and news offers, and reject extra/unrelated text", async () => {
  const h = examHome();
  const { book } = await (async () => {
    const partners = await h.port(SPEAKER).who.partners(SPEAKER);
    const people = await h.port(SPEAKER).withoutAccount();
    return { book: (await import("./familyQuestion.ts")).nameBook(partners, people, null) };
  })();
  const askOffer = "أسأل كريم: «تقدر تودي ماما للدكتور؟»؟";
  const tellOffer = "تحب أبلّغ كريم وسامي: «مش هقدر أودي ماما للدكتور»؟";
  for (const yes of ["موافقة، ابعتلهم", "موافق ابعتله", "آه ابعت", "ابعتلهم", "إي أرسل له"]) {
    assert(mayAgreeToOffer(yes, askOffer), `offer yes: ${yes}`);
    assertEquals(readYesToOffer(yes, askOffer, book)?.text, "تقدر تودي ماما للدكتور؟", `read offer: ${yes}`);
    assert(mayAgreeToTell(yes, tellOffer), `tell yes: ${yes}`);
    assertEquals(readYesToTell(yes, tellOffer, book)?.text, "مش هقدر أودي ماما للدكتور", `read tell: ${yes}`);
  }
  for (const no of ["لا", "موافقة، ابعتلهم إن ماما تعبانة", "ابعت لكريم ٥٠٠ جنيه"]) {
    assertEquals(mayAgreeToOffer(no, askOffer), false, `offer no: ${no}`);
    assertEquals(mayAgreeToTell(no, tellOffer), false, `tell no: ${no}`);
  }
});

Deno.test("newsOffer: child and no-account return null; mixed «خلي كريم يوديها» is not stolen by readOrders", async () => {
  const h = examHome();
  assertEquals(await h.offer(SPEAKER, "مش هقدر أودي ماما للدكتور، يوسف يوديها"), null);
  assertEquals(await h.offer(SPEAKER, "مش هقدر أودي ماما للدكتور، عم سيد يوديها"), null);

  const mixed = "رتبلي يوم بكرة، أنا في الشغل لحد ٦ ومش هقدر أودي ماما للدكتور، خلي كريم يوديها";
  assertEquals(await h.say(SPEAKER, mixed), null);
  assertEquals(await h.offer(SPEAKER, mixed), "أسأل كريم: «تقدر تودي ماما للدكتور؟»؟");
  assertEquals(h.rows, []);
});

Deno.test("Gulf handover: «ما اقدر اودي امي للدكتور، فهد يوديها» then «موافق ابعتله»", async () => {
  const h = examHome();
  const gulf = () => Promise.resolve(true);
  const said = "ما اقدر اودي امي للدكتور، فهد يوديها";
  assertEquals(await h.offer(SPEAKER, said, gulf), "أسأل فهد: «تقدر تودي امي للدكتور؟»؟");
  assertEquals(h.rows, []);
  await h.say(SPEAKER, "موافق ابعتله", gulf);
  assertEquals(h.rows.length, 1);
  assertEquals(h.rows[0].to_user_id, FAHD);
  assertEquals(h.rows[0].status, "delivered");
  assertEquals(h.rows[0].payload.free, true);
  assertEquals(h.rows[0].payload.question, "تقدر تودي امي للدكتور؟");
});

Deno.test("B.6: private refusals keep safe times naturally and never leak reason words or reason times", () => {
  const noura = "يا زاد معليش انا ما اقدر اجلس مع جدتي الليلة ولا اطلع معكم بكرة عندي مقابلة وظيفة ومابي احد من اهلي يدري عنها ابد لين يردون علي";
  const r1 = shareable(noura);
  assertEquals(r1, { text: "ما أقدر الليلة ولا بكرة", kept: true });
  for (const w of ["مقابلة", "وظيفة", "يردون", "اهلي", "يدري"]) assert(!r1.text!.includes(w), r1.text!);

  // Egyptian equivalent
  const eg = "معليش مش هقدر النهارده ولا بكرة عندي مقابلة شغل ومش عايز حد يعرف";
  assertEquals(shareable(eg), { text: "مش هقدر النهارده ولا بكرة", kept: true });

  // Day + clock time
  assertEquals(shareable("ما اقدر بكرة الساعة ٥ عندي مقابلة وما ابي حد يدري"), { text: "ما أقدر بكرة الساعة ٥", kept: true });

  // More than 2 times drops times
  assertEquals(shareable("ما اقدر الليلة ولا بكرة ولا يوم الخميس عندي مقابلة وما ابي حد يدري"), { text: "ما أقدر", kept: true });

  // Reason clause time never leaks
  const withReasonTime = shareable("ما اقدر الليلة ولا بكرة عندي مقابلة يوم الخميس ومابي احد يدري");
  assertEquals(withReasonTime, { text: "ما أقدر الليلة ولا بكرة", kept: true });
  assert(!withReasonTime.text!.includes("الخميس"));

  // Single-time and zero-time remain intact
  assertEquals(shareable("مش هقدر قبل ٤ ونص عندي سر ومحدش يعرف"), { text: "لا، قبل ٤ ونص", kept: true });
  assertEquals(shareable("مش هقدر اليوم ومحدش يعرف"), { text: "لا، اليوم", kept: true });
  assertEquals(shareable("مش هقدر ومحدش يعرف"), { text: "لا", kept: true });
});

Deno.test("a day-plan ask carries no handover offer; the handover alone still does (#1634)", () => {
  const had = Deno.env.get(FAMILY_MESH_FLAG);
  Deno.env.set(FAMILY_MESH_FLAG, "1");
  try {
    assertEquals(asksDayPlan("رتبلي يوم بكرة، أنا في الشغل لحد ٦ ومش هقدر أودي ماما للدكتور، كريم يوديها"), true);
    assertEquals(asksDayPlan("مش هقدر أودي ماما للدكتور، كريم يوديها"), false);
  } finally {
    had === undefined ? Deno.env.delete(FAMILY_MESH_FLAG) : Deno.env.set(FAMILY_MESH_FLAG, had);
  }
});
