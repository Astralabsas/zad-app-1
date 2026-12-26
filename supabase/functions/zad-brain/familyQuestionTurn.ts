// One turn of a question between relatives, before the model and before the caps: the question goes out in the asker's words, the
// answer comes back in the relative's, and nobody's free time is guessed. What was said is read in familyQuestion.ts; sending is
// the relay_to_partner tool, and the rows and permissions are execAgentAsk.ts.

import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { type AgentAskPort, type AskRow, execAskMemberAgent, passAnswerOn, supabaseAgentAskPort } from "./execAgentAsk.ts";
import { ASK_OPEN, groupOf, relayFailureReply, relayMissed, type RelayPort, supabaseRelayPort } from "./execFamilyRelay.ts";
import {
  answersIt, asksForReplies, type Book, type FamilyAsk, joinNames, matchAnswer, mayAgreeToOffer, mayAsk, mayAskFreeTime, nameBook, namedIn,
  offerToAsk, readAsk, readFreeTime, readYesToOffer, repliesAnswer, repliesOn, repliesText,
} from "./familyQuestion.ts";
import { loadSharedHistory } from "./sharedConversation.ts";

export interface FamilyTurnPort {
  /** The relay_to_partner tool, with its own checks and log. */
  relay(to: string, text: string): Promise<string>;
  who: Pick<RelayPort, "sender" | "partners" | "speakerRole">;
  /** Names at home with no account. */
  withoutAccount(): Promise<Array<{ name: string; relation: string | null }>>;
  asks: AgentAskPort;
  /** Zad's last words to this person, and when. */
  lastSaid(): Promise<{ text: string; at?: string } | null>;
}

export interface FamilyTurn {
  kind: "ask" | "answer" | "replies" | "free_time";
  reply: string;
  executed: Array<{ tool: string; ok: boolean; summary: string }>;
  /** People's names, which no dialect rewording may touch. */
  names: string[];
}

/** «لكريم»; «لـالحاج» and «لـSara» keep the name whole. */
const to = (name: string) => /^[ء-ي]/.test(name) && !/^[اأإ]ل/.test(name) ? `ل${name}` : `لـ${name}`;

/** Every sentence said here, so that gulfWording_test.ts reads them all. */
const SAY = {
  asked: (who: string, text: string) => `سألت ${who}: «${text}». هقولك أول ما يوصل رد.`,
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
  recorded: (who: string, facts: string) => `المتسجل عند ${who} في اليومين الجايين: ${facts}.`,
};

interface Home { book: Book; names: string[] }
async function homeOf(userId: string, port: FamilyTurnPort): Promise<Home> {
  const [partners, people, role] = await Promise.all([port.who.partners(userId), port.withoutAccount(), port.who.speakerRole?.(userId) ?? null]);
  const names = [...partners.flatMap((p) => [p.alias, p.label, ...(p.aliases ?? [])]), ...people.map((p) => p.name)];
  return { book: nameBook(partners, people, role), names: names.filter((n): n is string => !!n) };
}

/** Sends one question to the people it names. Who could not get it is said, never left out. */
async function send(ask: FamilyAsk, home: Home, port: FamilyTurnPort): Promise<FamilyTurn | null> {
  const names = [...home.names, ...ask.to.map((p) => p.name)];
  const reach = ask.to.filter((p) => p.id !== null).map((p) => p.name);
  const without = ask.to.filter((p) => p.id === null).map((p) => SAY.noAccount(p.name));
  if (!reach.length && !ask.group) return { kind: "ask", reply: [...without, SAY.invite].join("\n"), executed: [], names };
  const result = await port.relay(ask.group ?? reach.join("، "), ask.text);
  if (!result.startsWith("sent")) {
    const why = relayFailureReply(result);
    return why ? { kind: "ask", reply: [why, ...without].join("\n"), executed: [], names } : null;
  }
  const missed = relayMissed(result)?.split("، ") ?? [];
  const who = ask.group ? groupOf(ask.group) === "kids" ? SAY.kids : SAY.whole : joinNames(reach.filter((n) => !missed.includes(n)));
  const said = result.endsWith(ASK_OPEN) ? SAY.asked(who, ask.text) : SAY.sent(who, ask.text);
  return {
    kind: "ask", reply: [said, ...(missed.length ? [SAY.missed(joinNames(missed))] : []), ...without].join("\n"),
    executed: [{ tool: "relay_to_partner", ok: true, summary: SAY.receipt(who) }], names,
  };
}

export interface FamilyTurnInput {
  said: string;
  /** Zad's text right above this message, from the client: an offer to ask waits there for «آه». */
  last: string;
  /** The message this one replies to (Telegram). */
  quoted: string | null;
  /** Free questions waiting for this person, newest first. */
  open: readonly AskRow[];
}

/** null = not about a question between relatives: the turn goes on as before. */
export async function familyQuestionTurn(userId: string, turn: FamilyTurnInput, port: FamilyTurnPort, nowMs = Date.now()): Promise<FamilyTurn | null> {
  const { said, last, quoted, open } = turn;
  let home: Promise<Home> | null = null;
  const atHome = () => home ??= homeOf(userId, port);

  if (mayAgreeToOffer(said, last)) {
    const ask = readYesToOffer(said, last, (await atHome()).book);
    if (ask) return await send(ask, await atHome(), port);
  }

  const match = matchAnswer(said, open, quoted);
  if (match && (match.sure || answersIt(match, await port.lastSaid(), nowMs))) {
    const passed = await passAnswerOn(match.row, userId, match.words, port.asks, nowMs);
    if (typeof passed === "string") return null;
    const asker = match.row.payload.from_alias ?? "اللي سأل";
    return {
      kind: "answer", reply: (passed.kept ? SAY.passedPart : SAY.passed)(asker, passed.passed),
      executed: [{ tool: "answer_member_agent", ok: true, summary: SAY.passedReceipt(asker) }], names: [asker],
    };
  }

  if (asksForReplies(said)) {
    const rows = await port.asks.freeRows("from_user_id", userId, nowMs);
    if (rows.length) {
      const { book, names } = await atHome();
      const reply = repliesAnswer(rows, namedIn(said, book));
      if (reply) return { kind: "replies", reply, executed: [], names: [...names, ...rows.map((r) => r.payload.to_alias ?? "")] };
    }
  }

  if (mayAsk(said)) {
    const ask = readAsk(said, (await atHome()).book, groupOf);
    if (ask) return await send(ask, await atHome(), port);
  }
  return mayAskFreeTime(said) ? await freeTime(userId, said, await atHome(), port, nowMs) : null;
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

/** The model said «هسأل هالة ومريم» and ran nothing: the question goes now when the customer's own words name them. null = they do not. */
export async function askAfterClaim(userId: string, said: string, port: FamilyTurnPort): Promise<FamilyTurn | null> {
  const home = await homeOf(userId, port);
  const ask = readAsk(said, home.book, groupOf, true);
  return ask ? await send(ask, home, port) : null;
}

export function supabaseFamilyTurnPort(sb: SupabaseClient, userId: string, relay: FamilyTurnPort["relay"]): FamilyTurnPort {
  return {
    relay, who: supabaseRelayPort(sb), asks: supabaseAgentAskPort(sb),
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
  };
}
