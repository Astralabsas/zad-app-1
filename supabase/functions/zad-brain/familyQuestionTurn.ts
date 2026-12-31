// One turn of a question between relatives, before the model and before the caps: the question goes out in the asker's words, the
// answer comes back in the relative's, and nobody's free time is guessed. What was said is read in familyQuestion.ts; sending is
// the relay_to_partner tool, and the rows and permissions are execAgentAsk.ts.

import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { type AgentAskPort, type AskRow, changeAnswer, execAskMemberAgent, passAnswerOn, supabaseAgentAskPort } from "./execAgentAsk.ts";
import { ASK_OPEN, groupOf, relayFailureReply, relayMissed, type RelayPort, supabaseRelayPort } from "./execFamilyRelay.ts";
import {
  about, agree, answersIt, askedAbout, askedFirst, asksForReplies, type Book, changedAnswer, type FamilyAsk, joinNames, matchAnswer, mayAgreeToOffer, mayAgreeToSent,
  mayAgreeToTell, mayAsk, mayAskFreeTime, mayChangeAnswer, nameBook, namedIn, offerToAsk, plain, QUESTION_WORD, readAsk, readFreeTime, readNeed, readYesToOffer,
  readYesToTell, repliesAnswer, repliesOn, repliesText, SPENT, verdictOf, whoGoes, whoText, ZAD_VERB,
} from "./familyQuestion.ts";
import { parseFastPath } from "./fastPath.ts";
import { mayBeNews, readNews } from "./familyNews.ts";
import { type FamilyOrders, mayOrder, moreForThem, readOrders } from "./familyOrders.ts";
import { loadSharedHistory } from "./sharedConversation.ts";
import { type HappenedPort, supabaseHappenedPort } from "./askHappened.ts";
import { AT_A_TIME, partPhrase, partsOf, standing, workSaid } from "./familyWork.ts";
import { commitIntent } from "./commitIntent.ts";
import { outingRemainder, type StatedOuting, statedVisits } from "./outingChange.ts";
import type { LocalNow } from "./saidTime.ts";
import { isSurprise } from "./execFamilyRelay.ts";
import { sensitiveTopic } from "./sensitiveMemory.ts";

export interface FamilyTurnPort {
  /** The relay_to_partner tool, with its own checks and log. */
  relay(to: string, text: string): Promise<string>;
  who: Pick<RelayPort, "sender" | "partners" | "speakerRole">;
  /** Names at home with no account. */
  withoutAccount(): Promise<Array<{ name: string; relation: string | null }>>;
  asks: AgentAskPort;
  /** Zad's last words to this person, and when. */
  lastSaid(): Promise<{ text: string; at?: string } | null>;
  /** The day parts this person agreed to, for the answer to «حصل؟» (askHappened.ts). */
  happened?: HappenedPort;
  /** Applies an approved shared outing move for the appointment owner (outingChange.ts). */
  applyMove?(userId: string, move: NonNullable<AskRow["payload"]["move"]>): Promise<boolean>;
  /** Saves a clearly stated outing via the existing add_appointment tool (one door). */
  addAppointment?(input: StatedOuting, now: LocalNow & { time_zone?: string }): Promise<{ wrote: boolean; duplicate?: boolean; summary: string }>;
}

export interface FamilyTurn {
  kind: "ask" | "answer" | "replies" | "free_time" | "who" | "news";
  reply: string;
  executed: Array<{ tool: string; ok: boolean; summary: string }>;
  /** People's names, which no dialect rewording may touch. */
  names: string[];
}

/** «لكريم»; «لـالحاج» and «لـSara» keep the name whole. */
const to = (name: string) => /^[ء-ي]/.test(name) && !/^[اأإ]ل/.test(name) ? `ل${name}` : `لـ${name}`;

/** Every sentence said here, so that gulfWording_test.ts reads them all. */
const SAY = {
  asked: (who: string, text: string) => `سألت ${who}: «${text}».`,
  willTell: "هقولك أول ما يوصل رد.",
  sent: (who: string, text: string) => `وصّلت سؤالك ${to(who)}: «${text}».`,
  missed: (who: string) => `السؤال مااتبعتش ${to(who)}.`,
  noAccount: (name: string) => `اسم «${name}» مالوش حساب على زاد، فسؤاله عليك.`,
  invite: "ابعت دعوة من صفحة «عيلتي» وأوصّل أي سؤال بعدها.",
  receipt: (who: string) => `اتبعت السؤال لـ${who}`,
  passed: (asker: string, words: string) => `وصّلت ردك ${to(asker)}: «${words}».`,
  passedPart: (asker: string, words: string) => `وصّلت ${to(asker)} «${words}» بس، والسبب ماقلتوش.`,
  passedReceipt: (asker: string) => `وصل ردك لـ${asker}`,
  theirTime: (who: string) => `مواعيد ${who} خاصة ومقدرش أخمّنها.`,
  everyone: "أهل البيت",
  whole: "العيلة كلها",
  kids: "ولادك",
  askYourself: "الأحسن السؤال يكون منك.",
  nameOne: "قولّي أسأل مين.",
  changed: (asker: string, words: string) => `عرّفت ${asker} إن ردك اتغيّر: «${words}».`,
  changedPart: (asker: string, words: string) => `عرّفت ${asker} إن ردك اتغيّر: «${words}» بس، والسبب ماقلتوش.`,
  onlyYou: "فاضل إنت، أو حد من بره البيت. الميعاد نفسه زي ما هو.",
  takesYou: (who: string) => `اللي أكّد: ${who}.`,
  notYet: (asker: string, who: string) => `${asker} سأل ${who}، ولسه محدش أكّد.`,
  askThem: (asker: string) => `فيه رد وصل ${to(asker)}، اسأله عنه.`,
  recorded: (who: string, facts: string) => `المتسجل عند ${who} في اليومين الجايين: ${facts}.`,
  offerTell: (who: string, text: string) => `تحب أبلّغ ${who}: «${text}»؟`,
  toldNews: (who: string, text: string) => `بلّغت ${who}: «${text}».`,
  toldReceipt: (who: string) => `اتبلّغ ${who}`,
  moveDone: (who: string) => `تمام، عدّلت الميعاد وبلّغت ${who}.`,
  moveFailed: "ماقدرتش أعدّل الميعاد دلوقتي.",
  moveReceipt: "اتعدّل الميعاد",
  alreadyOn: (who: string, what: string) => `«${what}»: لسه على ${who}.`,
  savedOuting: (title: string, day: string, clock: string) => `سجّلت «${title}» يوم ${day} الساعة ${clock}.`,
};

/** Saves the outing before the orders, and the medical visits inside them. */
async function saveOutingIfAny(
  orders: FamilyOrders | null, said: string, book: Book, now: (LocalNow & { time_zone?: string }) | undefined, port: FamilyTurnPort,
  outingSaved = false,
): Promise<Pick<FamilyTurn, "reply" | "executed" | "names"> | null> {
  if (!orders || !now || !port.addAppointment) return null;
  const outing = !outingSaved && orders.around ? outingRemainder(orders.around, now)?.outing : undefined;
  const lines: string[] = [], executed: FamilyTurn["executed"] = [], names: string[] = [];
  const tz = now.time_zone ?? "UTC";
  for (const one of [...(outing ? [outing] : []), ...statedVisits(said, book, now)]) {
    if (!(await port.addAppointment(one, now)).wrote) continue;
    const when = new Date(one.starts_at);
    const day = when.toLocaleDateString("ar-EG", { timeZone: tz, weekday: "long" });
    const clock = when.toLocaleTimeString("ar-EG-u-nu-latn", { timeZone: tz, hour: "numeric", minute: "2-digit" });
    const line = SAY.savedOuting(one.title, day, clock);
    lines.push(line);
    executed.push({ tool: "add_appointment", ok: true, summary: line.slice(0, -1) });
    names.push(...[one.place_label, one.for_person].filter((n): n is string => !!n));
  }
  return lines.length ? { reply: lines.join("\n"), executed, names } : null;
}

const withSaved = (saved: Pick<FamilyTurn, "reply" | "executed" | "names">, res: FamilyTurn): FamilyTurn => ({
  ...res,
  reply: [saved.reply, res.reply].filter(Boolean).join("\n"),
  executed: [...saved.executed, ...res.executed],
  names: [...saved.names, ...res.names],
});

interface Home { book: Book; names: string[] }
export async function homeOf(userId: string, port: FamilyTurnPort): Promise<Home> {
  const [partners, people, role] = await Promise.all([port.who.partners(userId), port.withoutAccount(), port.who.speakerRole?.(userId) ?? null]);
  const names = [...partners.flatMap((p) => [p.alias, p.label, ...(p.aliases ?? [])]), ...people.map((p) => p.name)];
  return { book: nameBook(partners, people, role), names: names.filter((n): n is string => !!n) };
}

/** Sends each question to the people it names. Who could not get it is said, never left out. */
async function send(asks: readonly FamilyAsk[], home: Home, port: FamilyTurnPort, userId?: string, nowMs = Date.now()): Promise<FamilyTurn | null> {
  const names = [...home.names, ...asks.flatMap((a) => a.to.map((p) => p.name))], lines: string[] = [], without: string[] = [];
  const executed: FamilyTurn["executed"] = [];
  const hasReminder = !!userId && asks.some((a) => a.reminder && a.to.length === 1 && a.to[0].id && a.to[0].id !== "?");
  const mySent = hasReminder ? await port.asks.freeRows("from_user_id", userId, nowMs) : [];
  let waiting = false;
  for (const ask of asks) {
    if (ask.reminder && ask.to.length === 1 && ask.to[0].id && ask.to[0].id !== "?") {
      const toId = ask.to[0].id;
      const what = (ask.about ?? ask.text).replace(/[\s؟?.،,]+$/, "");
      const reqWords = about(what);
      const already = reqWords.length > 0 && mySent.some((r) => {
        if (r.to_user_id !== toId) return false;
        const st = standing(r, home.names);
        const openParts = st.left.filter((l) => !l.own && l.state !== "no");
        if (!openParts.length) return false;
        const noteNexts = (r.payload.notes ?? [])
          .filter((n) => n.by === toId && n.next && st.next.some((x) => x.text === n.next))
          .flatMap((n) => about(n.next!));
        const answer = r.payload.answer ?? "";
        const isPosAnswer = !!answer && (
          verdictOf(answer) === "yes" ||
          (verdictOf(answer) === null && workSaid(answer).some((s) => s.kind === "next" && AT_A_TIME(s.text)))
        );
        const positiveAnswer = isPosAnswer ? about(answer) : [];
        const yesPartWords = isPosAnswer ? openParts.filter((l) => l.state === "yes").flatMap((l) => about(l.part)) : [];
        const covered = [...noteNexts, ...positiveAnswer, ...yesPartWords];
        return covered.length > 0 && reqWords.every((w) => covered.some((c) => agree(w, c)));
      });
      if (already) {
        lines.push(SAY.alreadyOn(ask.to[0].name, what));
        continue;
      }
    }
    const reach = ask.to.filter((p) => p.id !== null).map((p) => p.name);
    without.push(...ask.to.filter((p) => p.id === null).map((p) => SAY.noAccount(p.name)));
    if (!reach.length && !ask.group) {
      if (asks.length === 1) without.push(SAY.invite);
      continue;
    }
    const result = await port.relay(ask.group ?? reach.join("، "), ask.text);
    if (!result.startsWith("sent")) {
      const why = relayFailureReply(result);
      // One question that failed for a reason nobody knows is the model's to answer; next to one that went out it is only said.
      if (!why && asks.length === 1) return null;
      lines.push(asks.length === 1 ? why! : SAY.missed(ask.group ? SAY.whole : joinNames(reach)));
      continue;
    }
    const missed = relayMissed(result)?.split("، ") ?? [];
    const who = ask.group ? groupOf(ask.group) === "kids" ? SAY.kids : SAY.whole : joinNames(reach.filter((n) => !missed.includes(n)));
    const open = result.endsWith(ASK_OPEN);
    waiting ||= open;
    lines.push((open ? SAY.asked : SAY.sent)(who, ask.text) + (open && asks.length === 1 ? ` ${SAY.willTell}` : ""));
    if (missed.length) lines.push(SAY.missed(joinNames(missed)));
    executed.push({ tool: "relay_to_partner", ok: true, summary: SAY.receipt(who) });
  }
  if (waiting && asks.length > 1) lines.push(SAY.willTell);
  return { kind: "ask", reply: [...lines, ...new Set(without)].join("\n"), executed, names };
}

export interface FamilyTurnInput {
  said: string;
  /** Zad's text right above this message, from the client: an offer to ask waits there for «آه». */
  last: string;
  /** The message this one replies to (Telegram). */
  quoted: string | null;
  /** Free questions waiting for this person, newest first. */
  open: readonly AskRow[];
  /** The ones they answered in the last two days. */
  answered?: readonly AskRow[];
  /** The customer writes Gulf Arabic: «تقدرين تجيبين», not «تقدري تجيبي». Asked only when there is an order to send. */
  gulf?: () => Promise<boolean>;
  /** True when familyReport already handled part of this message (e.g. a takeover in the same turn). */
  reported?: boolean;
  /** Caller's local date/time/timezone, used to save a clearly stated outing alongside orders. */
  now?: LocalNow & { time_zone?: string };
}

async function ordersIn(
  userId: string, said: string, atHome: () => Promise<Home>, port: FamilyTurnPort, gulf?: () => Promise<boolean>,
): Promise<FamilyOrders | null> {
  if (!mayOrder(said)) return null;
  const { book } = await atHome(), orders = readOrders(said, book, groupOf);
  if (!orders) return null;
  if (orders.statement) {
    const me = await port.who.sender(userId);
    const scope = me && await port.asks.scope(userId, me.familyId);
    if (!me || !scope || scope.degraded || scope.members.find((m) => m.id === userId)?.minor) return null;
  }
  return await gulf?.() ? readOrders(said, book, groupOf, true) : orders;
}

/** null = not about a question between relatives: the turn goes on as before. */
export async function familyQuestionTurn(userId: string, turn: FamilyTurnInput, port: FamilyTurnPort, nowMs = Date.now()): Promise<FamilyTurn | null> {
  const { said, quoted, open, answered = [] } = turn;
  const last = mayAgreeToSent(said, turn.last) ? (await port.lastSaid())?.text ?? turn.last : turn.last;
  let home: Promise<Home> | null = null;
  const atHome = () => home ??= homeOf(userId, port);

  if (mayAgreeToOffer(said, last)) {
    const ask = readYesToOffer(said, last, (await atHome()).book);
    if (ask) return await send([ask], await atHome(), port, userId, nowMs);
  }

  if (mayAgreeToTell(said, last)) {
    const news = readYesToTell(said, last, (await atHome()).book);
    const told = news && await tell(news, await atHome(), port);
    if (told) return told;
  }

  const match = matchAnswer(said, open, quoted);
  if (match && (match.sure || answersIt(match, await port.lastSaid(), nowMs))) {
    if (match.row.payload.move) {
      const verdict = verdictOf(match.words);
      if (verdict === "yes") {
        if (!port.applyMove) return null;
        const ok = await port.applyMove(userId, match.row.payload.move);
        if (!ok) return { kind: "answer", reply: SAY.moveFailed, executed: [], names: [] };
        const passed = await passAnswerOn(match.row, userId, match.words, port.asks, nowMs, { told: match.told, names: (await atHome()).names });
        if (typeof passed === "string") return null;
        const proposer = match.row.payload.from_alias ?? "اللي سأل";
        return {
          kind: "answer", reply: SAY.moveDone(proposer),
          executed: [{ tool: "update_appointment", ok: true, summary: SAY.moveReceipt }], names: [proposer],
        };
      }
    }
    const passed = await passAnswerOn(match.row, userId, match.words, port.asks, nowMs, { told: match.told, names: (await atHome()).names });
    if (typeof passed === "string") return null;
    const asker = match.row.payload.from_alias ?? "اللي سأل";
    return {
      kind: "answer", reply: (passed.kept ? SAY.passedPart : SAY.passed)(asker, passed.passed),
      executed: [{ tool: "answer_member_agent", ok: true, summary: SAY.passedReceipt(asker) }], names: [asker],
    };
  }

  if (!match && answered.length && mayChangeAnswer(said)) {
    const change = changedAnswer(said, answered, (await port.lastSaid())?.text ?? last);
    const passed = change && await changeAnswer(change.row, change.words, port.asks, { told: change.told, names: (await atHome()).names });
    if (passed) {
      const asker = change.row.payload.from_alias ?? "اللي سأل";
      return {
        kind: "answer", reply: (passed.kept ? SAY.changedPart : SAY.changed)(asker, passed.passed),
        executed: [{ tool: "answer_member_agent", ok: true, summary: SAY.passedReceipt(asker) }], names: [asker],
      };
    }
  }

  if (asksForReplies(said)) {
    const rows = await port.asks.freeRows("from_user_id", userId, nowMs);
    if (rows.length) {
      const { book, names } = await atHome();
      const reply = repliesAnswer(rows, namedIn(said, book));
      if (reply) return { kind: "replies", reply, executed: [], names: [...names, ...rows.map((r) => r.payload.to_alias ?? "")] };
    }
  }

  // «اسأل فهد يجيب التمر وشوف أبو فهد يكلم الفني»: each order goes to its own person. With more in the message the model reads it all.
  const orders = await ordersIn(userId, moreForThem(said, last) ?? said, atHome, port, turn.gulf);
  const preferOrders = !!orders?.whole && !QUESTION_WORD.test(plain(said));
  const ask = !preferOrders && (orders?.orders.length ?? 0) < 2 && mayAsk(said) ? readAsk(said, (await atHome()).book, groupOf, askedFirst(said)) : null;
  if (ask) return await send([ask], await atHome(), port, userId, nowMs);
  const reportedOnly = !!turn.reported && !!orders && !orders.whole &&
    !ZAD_VERB.test(plain(said)) && !SPENT.test(plain(said)) && !parseFastPath(said) &&
    !/(?:^|\s)(?:كشته|طلعه|رحله|خروجه|عزومه)(?=\s|$)/.test(plain(said));
  const outingRem = !orders?.whole && !orders?.more && orders?.around && turn.now ? outingRemainder(orders.around, turn.now) : null;
  const outingWhole = !!outingRem && outingRem.leftWords.length <= 2 &&
    !ZAD_VERB.test(plain(orders!.around!)) && !SPENT.test(outingRem.leftWords.join(" ")) && !parseFastPath(orders!.around!);
  if (orders?.whole || reportedOnly || outingWhole) {
    const sent = await send(orders!.orders, await atHome(), port, userId, nowMs);
    if (!sent) return null;
    const saved = await saveOutingIfAny(orders, said, (await atHome()).book, turn.now, port);
    return saved ? withSaved(saved, sent) : sent;
  }
  const who = whoGoes(said);
  if (who) {
    const reply = await whoTakesIt(userId, who, await atHome(), port, nowMs);
    if (reply) return reply;
  }
  return mayAskFreeTime(said) ? await freeTime(userId, said, await atHome(), port, nowMs) : null;
}

/** «مين هيوصل ماما؟»، «مين هيوصلني؟»: from the answers that came. The asker reads their words; the one it is about, only who said yes. */
async function whoTakesIt(
  userId: string, q: NonNullable<ReturnType<typeof whoGoes>>, { book, names }: Home, port: FamilyTurnPort, nowMs: number,
): Promise<FamilyTurn | null> {
  const me = await port.who.sender(userId);
  if (!me) return null;
  const answer = (...lines: string[]): FamilyTurn => ({ kind: "who", reply: lines.join("\n"), executed: [], names });
  const [scope, mine] = await Promise.all([port.asks.scope(userId, me.familyId), port.asks.freeRows("from_user_id", userId, nowMs)]);
  const self = scope.members.find((m) => m.id === userId);
  if (!self || scope.degraded) return null;
  const adults = scope.members.filter((m) => m.id !== userId && !m.minor);
  const rows = askedAbout(mine, q.text);
  const people = rows.length ? repliesOn(rows, rows[0].payload.question ?? "") : [];
  if (people.length) {
    const open = !people.some((p) => !p.answer || verdictOf(p.answer) === "yes");
    const subject = namedIn(rows[0].payload.question ?? "", book).ids;
    const rest = adults.filter((m) => !people.some((p) => p.id === m.id) && !subject.includes(m.id)).map((m) => m.alias);
    const askText = (() => {
      const q0 = rows[0].payload.question ?? "", handed = new Set((rows[0].payload.notes ?? []).flatMap((n) => n.handed?.parts ?? []));
      if (!handed.size) return q0;
      const parts = partsOf(q0, names), left = parts.flatMap((_, i) => handed.has(i) ? [] : [partPhrase(parts, i, names)]);
      return left.length ? `${/^ت/.test(left[0]) ? "تقدر " : ""}${left.join(" و")}؟` : q0;
    })();
    return answer(whoText(people), ...(!open ? [] : [rest.length ? offerToAsk(rest, askText) : SAY.onlyYou]));
  }
  if (q.me) {
    const alias = plain(self.alias).split(" ").at(-1)!;
    const about = askedAbout(await port.asks.freeRows("family_id", me.familyId, nowMs), q.text)
      .filter((r) => r.from_user_id !== userId && plain(r.payload.question ?? "").split(" ").includes(alias));
    if (about.length) {
      const people = repliesOn(about, about[0].payload.question ?? "").filter((p) => p.id !== userId), asker = about[0].payload.from_alias ?? "حد من البيت";
      const yes = people.filter((p) => p.answer && verdictOf(p.answer) === "yes");
      // «أيوه» alone is all that is kept of a yes said in private (shareable): it was for the asker.
      const told = yes.filter((p) => !/^أيوه(?:،|$)/.test(p.answer!)).map((p) => p.name);
      if (told.length) return answer(SAY.takesYou(joinNames(told)));
      return answer(yes.length ? SAY.askThem(asker) : SAY.notYet(asker, joinNames(people.map((p) => p.name))));
    }
  }
  // Nobody was asked yet: the offer, when it is about somebody at home and not about a delivery.
  const about = namedIn(q.text, book).ids;
  if (self.minor || !(q.me || about.length)) return null;
  const free = adults.filter((m) => !about.includes(m.id)).map((m) => m.alias);
  const text = q.me ? q.text.replace(/يوصلني|يوديني|ياخدني|ياخذني|يساعدني/, (v) => `${v.slice(0, -2)} ${self.alias}`) : q.text;
  return free.length ? answer("لسه محدش أكّد.", offerToAsk(free, `${text.replace(/[\s؟?.،]+$/, "").replace(/^(?:طب|طيب|و)\s+/, "")}؟`)) : null;
}

/** «محتاجة حد يوصلني» in a message about something else: the offer to ask, for the end of the reply. */
export async function needOffer(userId: string, said: string, port: FamilyTurnPort): Promise<string | null> {
  if (!readNeed(said, "x")) return null;
  const me = await port.who.sender(userId);
  const scope = me && await port.asks.scope(userId, me.familyId), self = scope?.members.find((m) => m.id === userId);
  if (!scope || !self || scope.degraded || self.minor) return null;
  const adults = scope.members.filter((m) => m.id !== userId && !m.minor).map((m) => m.alias);
  return adults.length ? offerToAsk(adults, readNeed(said, self.alias)!) : null;
}

/** «آه» to the offer of newsOffer: the text shown in it, and nothing else. */
async function tell({ to, text }: { to: FamilyAsk["to"]; text: string }, { names }: Home, port: FamilyTurnPort): Promise<FamilyTurn | null> {
  const reach = to.filter((p) => p.id !== null).map((p) => p.name);
  if (!reach.length) return null;
  const result = await port.relay(reach.join("، "), text), all = [...names, ...reach];
  const answer = (reply: string, executed: FamilyTurn["executed"] = []): FamilyTurn => ({ kind: "news", reply, executed, names: all });
  if (!result.startsWith("sent")) {
    const why = relayFailureReply(result);
    return why ? answer(why) : null;
  }
  const missed = relayMissed(result)?.split("، ") ?? [], who = joinNames(reach.filter((n) => !missed.includes(n)));
  const lines = [SAY.toldNews(who, text), ...(missed.length ? [SAY.missed(joinNames(missed))] : [])];
  return answer(lines.join("\n"), [{ tool: "relay_to_partner", ok: true, summary: SAY.toldReceipt(who) }]);
}

export interface NewsOfferContext {
  /** Offer appended after the model reply if the turn did not already ask/relay. */
  offer: string;
  /** Server facts given to the model before it writes (non-empty for a handover ask). */
  block: string;
}

/** «ما بروم اجيب حمودي» / handover: computes the trailing offer and, for a handover, the server facts the model needs first. */
export async function newsOfferContext(
  userId: string,
  said: string,
  port: FamilyTurnPort,
  gulf?: () => Promise<boolean>,
  nowMs = Date.now(),
): Promise<NewsOfferContext | null> {
  if (!mayBeNews(said)) return null;
  const { book } = await homeOf(userId, port);
  const first = readNews(said, book);
  if (!first) return null;
  const news = first.ask && await gulf?.() ? readNews(said, book, true) : first;
  if (!news) return null;
  const me = await port.who.sender(userId);
  const scope = me && await port.asks.scope(userId, me.familyId), self = scope?.members.find((m) => m.id === userId);
  if (!scope || !self || scope.degraded || self.minor) return null;
  if (news.ask) {
    const who = scope.members.find((m) => m.id === news.ask!.to.id && m.id !== userId && !m.minor);
    if (!who) return null;
    const offer = offerToAsk([who.alias], news.ask.text);
    let scheduleLine = `جدول ${who.alias} خاص ومش متشارك — ماتنسبش ليه شغل أو مواعيد من عندك.`;
    if (scope.can(who.id, "schedule")) {
      const facts = await port.asks.facts(who.id, me.familyId, "schedule", nowMs)
        .then((rows) => rows.filter((f) => f.note.trim() && !sensitiveTopic(f.note) && !isSurprise(f.note)))
        .catch(() => null);
      scheduleLine = facts === null
        ? `جدول ${who.alias} ماتقراش دلوقتي — ماتنسبش ليه شغل أو مواعيد من عندك.`
        : facts.length
        ? `المواعيد المشتركة المسجلة لـ${who.alias}: ${facts.map((f) => f.note.trim()).join("، ")}.`
        : `مواعيد ${who.alias} المشتركة مفيهاش حاجة مسجلة في اليومين الجايين — ماتنسبش ليه شغل أو ارتباط من عندك.`;
    }
    const block =
      `\n=== طلب لسه ماتسألش (حقيقة من السيرفر) ===\n` +
      `- اللي بيكلمك هو ${self.alias}: أي كلام عن «أنا/شغلي/مش هقدر» يخص ${self.alias} مش ${who.alias}.\n` +
      `- ${who.alias} لسه ماتسألش ولا وافق على «${news.ask.text}» — السيرفر هيعرض في آخر الرد يسأله، فماتقولش إنه هيعملها كأنها خلصت، وماتكررش عرض السؤال.\n` +
      `- ${scheduleLine}\n` +
      `=== نهاية الطلب ===\n`;
    return { offer, block };
  }
  const adults = scope.members.filter((m) => m.id !== userId && !m.minor && !news.about.includes(m.id)).map((m) => m.alias);
  return adults.length ? { offer: SAY.offerTell(joinNames(adults), news.text), block: "" } : null;
}

/** «ما بروم اجيب حمودي», which nobody asked about: the offer to tell, for the end of the reply. */
export async function newsOffer(userId: string, said: string, port: FamilyTurnPort, gulf?: () => Promise<boolean>): Promise<string | null> {
  return (await newsOfferContext(userId, said, port, gulf))?.offer ?? null;
}

/** «هالة فاضية…؟» and «مين فينا…؟»: what they already answered, what they let the asker see, or an offer to ask. Never a guess. */
async function freeTime(userId: string, said: string, { book, names }: Home, port: FamilyTurnPort, nowMs: number): Promise<FamilyTurn | null> {
  const q = readFreeTime(said, book);
  if (!q) return null;
  const answer = (...lines: string[]): FamilyTurn => ({ kind: "free_time", reply: lines.join(" "), executed: [], names });
  if (q.who?.id === null) return answer(SAY.noAccount(q.who.name));

  const me = await port.who.sender(userId);
  if (!me) return null;
  const [scope, rows] = await Promise.all([port.asks.scope(userId, me.familyId), port.asks.freeRows("from_user_id", userId, nowMs)]);
  const others = scope.members.filter((m) => m.id !== userId);
  const theirs = q.who ? others.find((m) => m.id === q.who!.id) : null;
  if (theirs?.minor || (q.who && !theirs) || !others.length) return null; // a child's day, or another home: as before

  const known = repliesOn(rows, q.text).filter((p) => !theirs || p.id === theirs.id);
  if (known.length) return answer(repliesText(known));
  const minor = scope.members.find((m) => m.id === userId)?.minor === true;
  const adults = theirs ? [q.who!.name] : others.filter((m) => !m.minor).map((m) => m.alias);
  const next = minor ? SAY.askYourself : scope.degraded || !adults.length ? SAY.nameOne : offerToAsk(adults, q.text);
  if (theirs && scope.can(theirs.id, "schedule") && (await port.asks.facts(theirs.id, me.familyId, "schedule", nowMs)).length) {
    const told = await execAskMemberAgent(userId, { to: theirs.alias, question: q.text, domain: "schedule" }, port.asks, nowMs);
    const facts = /^answer:[\s\S]*?الإجابة: ([\s\S]+)\. قولها للعميل/.exec(told)?.[1];
    if (facts) return answer(SAY.recorded(theirs.alias, facts), next);
  }
  return answer(SAY.theirTime(theirs ? q.who!.name : SAY.everyone), next);
}

/** Is [name] in the receipts by itself: «أبو طلال» is not طلال, and «عليا» is not علي. */
export function sentTo(receipts: readonly string[], name: string, home: readonly string[]): boolean {
  const longer = home.filter((n) => n !== name && n.includes(name)).sort((a, b) => b.length - a.length);
  const alone = new RegExp(`(?<!\\p{L})(?:و|ل|لـ|ول|ولـ)?${name.replace(/[.*+?^${}()|[\]\\]/g, "\\$&")}(?!\\p{L})`, "u");
  return receipts.some((r) => alone.test(longer.reduce((t, n) => t.replaceAll(n, " "), r)));
}

/** The model said «هسأل هالة ومريم» and ran nothing: the question goes now when the customer's own words name them. null = they do not. */
export async function askAfterClaim(
  userId: string, said: string, port: FamilyTurnPort, gulf?: () => Promise<boolean>, alreadySentTo: readonly string[] = [],
  now?: LocalNow & { time_zone?: string }, alreadySavedAppt = false,
): Promise<FamilyTurn | null> {
  const home = await homeOf(userId, port);
  const fullOrders = await ordersIn(userId, said, () => Promise.resolve(home), port, gulf);
  const rawOrders = fullOrders?.orders ?? [];
  const orders = alreadySentTo.length
    ? rawOrders.filter((o) => !o.to.length || o.to.some((p) => !sentTo(alreadySentTo, p.name, home.names)))
    : rawOrders;
  // A visit inside an order is saved even when the model saved something else; the port refuses one already there.
  const withOuting = async (res: FamilyTurn | null): Promise<FamilyTurn | null> => {
    if (!res) return res;
    const saved = await saveOutingIfAny(fullOrders, said, home.book, now, port, alreadySavedAppt);
    return saved ? withSaved(saved, res) : res;
  };
  if (alreadySentTo.length && rawOrders.length) {
    if (orders.length) return await withOuting(await send(orders, home, port, userId));
    const saved = await saveOutingIfAny(fullOrders, said, home.book, now, port, alreadySavedAppt);
    return saved && { kind: "ask", ...saved };
  }
  const preferOrders = orders.length > 0 && !QUESTION_WORD.test(plain(said));
  const ask = !preferOrders && orders.length < 2 ? readAsk(said, home.book, groupOf, true) : null;
  return await withOuting(ask ? await send([ask], home, port, userId) : orders.length ? await send(orders, home, port, userId) : null);
}

export function supabaseFamilyTurnPort(sb: SupabaseClient, userId: string, relay: FamilyTurnPort["relay"]): FamilyTurnPort {
  return {
    relay, who: supabaseRelayPort(sb), asks: supabaseAgentAskPort(sb), happened: supabaseHappenedPort(sb, userId),
    async withoutAccount() {
      const { data } = await sb.from("zad_household_members").select("display_name,relation").eq("user_id", userId)
        .is("archived_at", null).is("linked_user_id", null).is("family_member_id", null).neq("kind", "self").limit(60);
      return ((data ?? []) as Array<{ display_name: string | null; relation: string | null }>)
        .flatMap((r) => r.display_name ? [{ name: r.display_name, relation: r.relation }] : []);
    },
    async lastSaid() {
      const last = (await loadSharedHistory(sb, userId))?.findLast((t) => t.role === "assistant");
      return last ? { text: String(last.text), at: last.at } : null;
    },
    async applyMove(uid, move) {
      const patch: Record<string, unknown> = { starts_at: move.starts_at };
      if (move.title) patch.title = move.title;
      if (move.place_label !== undefined) patch.place_label = move.place_label;
      const w = await commitIntent(sb, uid, { source: "app_chat", runId: null }, "update_appointment", move, "appointment.updated", {
        item_id: move.appointment_id, patch,
      });
      return w.ok;
    },
  };
}
