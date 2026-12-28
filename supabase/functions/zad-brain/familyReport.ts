// «شريت التمر والحلا ودفعت ٣٦٠ ريال، بس الخياط كان مقفل»: said by whoever was asked, or by somebody nobody asked. The part that is
// done closes, the asker hears what is done and what is left, and nobody is sent to do it again. Before the model; familyWork.ts reads
// the words. What was paid is offered as an expense card to who paid it: only their press makes it spending.
import { plain, PRIVATE, ZAD_VERB, LEADS_WITH_ORDER, joinNames } from "./familyQuestion.ts";
import { happenedAnswer, NEWS_BODY } from "./askHappened.ts";
import { type AskRow } from "./execAgentAsk.ts";
import { type FamilyTurnPort, homeOf } from "./familyQuestionTurn.ts";
import { mayReport, medical, partsOf, reportsOn, spentOn, standing } from "./familyWork.ts";
import { mayBuy } from "./openPlan.ts";
import { sensitiveTopic } from "./sensitiveMemory.ts";

export interface FamilyReport {
  reply: string;
  /** Nothing else in the message: the turn ends here. */
  whole: boolean;
  spent: { amount: number; title: string } | null;
  /** What they said they did, for the home's shopping list. */
  did: string[];
  executed: Array<{ tool: string; ok: boolean; summary: string }>;
  names: string[];
}

const q = (s: string) => `«${s.trim().replace(/[\s.؟?]+$/, "").slice(0, 160)}»`;
/** Every sentence said here, so that gulfWording_test.ts reads them all. */
const SAY = {
  news: (who: string) => `خبر من ${who}`,
  paid: (amount: string) => `اتدفع ${amount}.`,
  open: (what: string) => `لسه مش محلول: ${what}.`,
  next: (what: string) => `الجاي: ${what}.`,
  left: (what: string) => `لسه فاضل: ${what}.`,
  someone: (what: string) => `محتاج حد تاني: ${what}.`,
  urgent: (what: string) => `محتاج حد تاني دلوقتي، ومايتأجلش: ${what}.`,
  closed: (who: string) => `طلب كان عليك اتقفل، والخبر من ${who}`,
  noNeed: (what: string) => `${what}: خلصت، ومفيش داعي تعملها تاني.`,
  told: (who: string) => `تمام، بلّغت ${who}.`,
  noted: "تمام، حسبتها خلصت.",
  receipt: (who: string) => `اتبلّغ ${who} باللي خلص`,
};

/** A question in the same message is read by the model; the rest is still news. */
function newsIn(said: string): { news: string; whole: boolean } {
  const pieces = said.split(/(?<=[؟?!.\n])/), news = pieces.filter((s) => !/[؟?]/.test(s)).join("").trim();
  const order = news.split(/[،,.؛!\n]/).some((c) => ZAD_VERB.test(plain(c)) || LEADS_WITH_ORDER.test(plain(c).replace(/^و(?=.{2})/, "")));
  return { news, whole: !order && news.length === said.trim().length };
}

/** null = it reports nothing about what was asked at home, and the turn goes on as before. */
export async function familyReport(userId: string, said: string, port: FamilyTurnPort, nowMs = Date.now()): Promise<FamilyReport | null> {
  // «آه» right after «حصل؟» closes that day part, before anything reads it as news about an ask.
  const happened = port.happened && await happenedAnswer(said, port.happened, () => port.lastSaid(), (...a) => port.asks.notify(...a),
    async () => (await port.who.sender(userId))?.alias ?? "فرد من البيت", nowMs);
  if (happened && !happened.chat) {
    return {
      reply: happened.reply, whole: true, spent: null, did: [], names: happened.names,
      executed: happened.closed ? [{ tool: "answer_member_agent", ok: true, summary: happened.reply.slice(0, -1) }] : [],
    };
  }
  // «آه» to «حصل؟» on a part agreed in the chat: that row and that part, nothing read from the words.
  const chat = happened ? happened.chat : undefined;
  const { news, whole } = chat ? { news: "", whole: true } : newsIn(said);
  if (!chat && !mayReport(news)) return null;
  const me = await port.who.sender(userId);
  const rows = me ? await port.asks.freeRows("family_id", me.familyId, nowMs) : [];
  if (!me || !rows.length) return null;
  const [scope, home] = await Promise.all([port.asks.scope(userId, me.familyId), homeOf(userId, port)]);
  const self = scope.members.find((m) => m.id === userId);
  if (!self || scope.degraded) return null;
  const name = me.alias ?? self.alias, names = [...new Set([...home.names, ...scope.members.map((m) => m.alias)])];
  // A question kept between two people, or a grown-up matter for a child, is not theirs to hear about.
  const open = rows.filter((r) => {
    const text = r.payload.question ?? "";
    return r.to_user_id === userId || r.from_user_id === userId || (!self.minor && !PRIVATE.test(plain(text)) && !sensitiveTopic(text));
  });
  const hit: Array<{ row: AskRow; was: string[]; now: string[]; note: ReturnType<typeof reportsOn>[number]["note"] }> = [];
  const by = { by: userId, name, at: new Date(nowMs).toISOString() };
  const reported = chat
    ? open.filter((r) => r.id === chat.row.id).map((row) => ({ row, note: { ...by, did: q(NEWS_BODY.replace("{what}", chat.part)).slice(1, -1), parts: [chat.index] } }))
    : reportsOn(news, by, open, names);
  for (const { row, note } of reported as ReturnType<typeof reportsOn>) {
    if (row.payload.notes?.some((n) => n.by === userId && n.did === note.did)) continue; // said twice
    const next: AskRow = { ...row, payload: { ...row.payload, notes: [...row.payload.notes ?? [], note] } };
    const left = standing(next, names).left, asked = row.to_user_id === userId;
    const was = standing(row, names).left.filter((l) => l.state !== "no").map((l) => l.part);
    // A part nobody has done yet keeps the question open for them.
    const to = row.status === "done" || !left.some((l) => l.state !== "no") ? "done" as const : "delivered" as const;
    if (asked && to === "done" && !next.payload.answer && note.did) next.payload.answer = note.did;
    if (!await port.asks.settle(row.id, row.status, to, { ...next.payload })) continue;
    hit.push({ row: { ...next, status: to }, was, now: left.map((l) => l.part), note });
  }
  if (!hit.length) return null;

  const all = rows.map((r) => hit.find((h) => h.row.id === r.id)?.row ?? r);
  /** What still needs somebody, among [mine]. */
  const leftOf = (asker: string, mine: readonly AskRow[]) => {
    const ids = new Set(mine.map((r) => r.id));
    return standing(all.filter((r) => r.from_user_id === asker), names).left.filter((l) => ids.has(l.row))
      .map((l) => (l.state !== "no" ? SAY.left : medical(l.part) ? SAY.urgent : SAY.someone)(q(l.part)));
  };
  const currency = /جنيه|ريال|درهم|دينار/.exec(news)?.[0], told: string[] = [];
  for (const asker of new Set(hit.map((h) => h.row.from_user_id))) {
    if (asker === userId) continue;
    const theirs = hit.filter((h) => h.row.from_user_id === asker), { note } = theirs[0];
    const lines = [
      ...(note.did ? [q(note.did)] : []), ...(note.paid ? [SAY.paid(`${note.paid}${currency ? ` ${currency}` : ""}`)] : []),
      ...(note.open ? [SAY.open(q(note.open))] : []), ...(note.next ? [SAY.next(q(note.next))] : []), ...leftOf(asker, theirs.map((h) => h.row)),
    ];
    await port.asks.notify(asker, SAY.news(name), lines.join("\n"), [name, ...names, ...[note.did, note.open, note.next].filter((s): s is string => !!s), ...theirs.flatMap((h) => h.now)]);
    told.push(theirs[0].row.payload.from_alias ?? scope.members.find((m) => m.id === asker)?.alias ?? SAY_FAMILY);
  }
  for (const h of hit) {
    const to = h.row.to_user_id ?? "", closed = h.was.filter((p) => !h.now.includes(p));
    if (!to || to === userId || !closed.length) continue;
    await port.asks.notify(to, SAY.closed(name), closed.map((p) => SAY.noNeed(q(p))).join("\n"), [name, ...closed]);
  }
  // Who was not asked hears who was told, and no more of the plan.
  const mine = hit.filter((h) => h.row.to_user_id === userId || h.row.from_user_id === userId);
  const rest = [...new Set(mine.flatMap((h) => leftOf(h.row.from_user_id, [h.row])))];
  const paid = hit[0].note.paid ?? 0, who = joinNames(told);
  return {
    did: [...new Set(hit.flatMap(({ row, note }) => {
      if (!note.did) return [];
      // The list may name it as it was asked for («إبر أنسولين بو بدر»), and they say «شريت علبة إبر أنسولين».
      const asked = partsOf(row.payload.question ?? "", names);
      return [note.did, ...(mayBuy(note.did) ? (note.parts ?? []).map((i) => `شريت ${asked[i].text}`) : [])];
    }))],
    reply: [told.length ? SAY.told(who) : SAY.noted, ...rest].join("\n"), whole,
    spent: paid ? { amount: paid, title: spentOn(news) || partsOf(hit[0].row.payload.question ?? "", names)[0]?.text || SAY_HOME } : null,
    executed: told.length ? [{ tool: "answer_member_agent", ok: true, summary: SAY.receipt(who) }] : [], names: [...names, ...told],
  };
}
const SAY_FAMILY = "العيلة", SAY_HOME = "مصروف البيت";
