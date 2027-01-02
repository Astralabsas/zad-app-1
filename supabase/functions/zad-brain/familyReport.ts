// «شريت التمر والحلا ودفعت ٣٦٠ ريال، بس الخياط كان مقفل»: said by whoever was asked, or by somebody nobody asked. The part that is
// done closes, the asker hears what is done and what is left, and nobody is sent to do it again. Before the model; familyWork.ts reads
// the words. What was paid is offered as an expense card to who paid it: only their press makes it spending.
import { mayOrder, readOrders } from "./familyOrders.ts";
import { groupOf } from "./execFamilyRelay.ts";
import { about, agree, plain, PRIVATE, ZAD_VERB, LEADS_WITH_ORDER, joinNames } from "./familyQuestion.ts";
import { happenedAnswer, NEWS_BODY, partSaidAnswer } from "./askHappened.ts";
import { type AskRow } from "./execAgentAsk.ts";
import { type FamilyTurnPort, homeOf } from "./familyQuestionTurn.ts";
import { mayReport, saysPaidIt, mayTakeOver, medical, partPhrase, partsOf, reportsOn, spentOn, standing, takesOver } from "./familyWork.ts";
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
  noNeedFem: (what: string) => `${what}: خلصت، ومفيش داعي تعمليها تاني.`,
  taken: (what: string, who: string) => `${what}: بقت على ${who}.`,
  takenNoNeed: (what: string, who: string) => `${what}: بقت على ${who}، ومفيش داعي تعملها.`,
  takenNoNeedFem: (what: string, who: string) => `${what}: بقت على ${who}، ومفيش داعي تعمليها.`,
  onYou: (what: string) => `تمام، ${what} بقت عليك.`,
  onYouTold: (what: string, who: string) => `تمام، ${what} بقت عليك، وبلّغت ${who}.`,
  told: (who: string) => `تمام، بلّغت ${who}.`,
  toldFem: (who: string) => `تسلمي، بلّغت ${who}.`,
  noted: "تمام، حسبتها خلصت.",
  notedFem: "تسلمي، حسبتها خلصت.",
  receipt: (who: string) => `اتبلّغ ${who} باللي خلص`,
  takenReceipt: (who: string) => `اتبلّغ ${who}`,
};

const isWomanAsk = (q: string) => /(?:^|\s)(?:تقدري|تقدرين|عليكي|عليج)(?=\s|$)/.test(plain(q));
const LATER_WORD = /(?<!\p{L})(?:بكر[ةه]|بكرا|با[جچك]ر|غد[اًا]?)(?!\p{L})/u;

/** A question in the same message is read by the model; the rest is still news. */
function newsIn(said: string): { news: string; whole: boolean } {
  const pieces = said.split(/(?<=[؟?!.\n])/), news = pieces.filter((s) => !/[؟?]/.test(s)).join("").trim();
  const order = news.split(/[،,.؛!\n]/).some((c) => ZAD_VERB.test(plain(c)) || LEADS_WITH_ORDER.test(plain(c).replace(/^و(?=.{2})/, "")));
  return { news, whole: !order && news.length === said.trim().length };
}

/** null = it reports nothing about what was asked at home, and the turn goes on as before. */
export async function familyReport(userId: string, said: string, port: FamilyTurnPort, nowMs = Date.now()): Promise<FamilyReport | null> {
  // «آه» right after «حصل؟» closes that day part, before anything reads it as news about an ask.
  // A clear «خلصت» with no «حصل؟» before it answers today's one part the same way.
  const notify = (...a: Parameters<FamilyTurnPort["asks"]["notify"]>) => port.asks.notify(...a);
  const meName = async () => (await port.who.sender(userId))?.alias ?? "فرد من البيت";
  const happened = port.happened && (await happenedAnswer(said, port.happened, () => port.lastSaid(), notify, meName, nowMs) ??
    await partSaidAnswer(said, port.happened, () => port.lastSaid(), notify, meName, nowMs));
  if (happened && !happened.chat) {
    return {
      reply: happened.reply, whole: true, spent: null, did: [], names: happened.names,
      executed: happened.closed ? [{ tool: "answer_member_agent", ok: true, summary: happened.reply.slice(0, -1) }] : [],
    };
  }
  // «آه» to «حصل؟» on a part agreed in the chat: that row and that part, nothing read from the words.
  const chat = happened ? happened.chat : undefined;
  let { news, whole } = chat ? { news: "", whole: true } : newsIn(said);
  if (!chat && !mayReport(news) && !mayTakeOver(news)) return null;
  const me = await port.who.sender(userId);
  const rows = me ? await port.asks.freeRows("family_id", me.familyId, nowMs) : [];
  if (!me || !rows.length) return null;
  const [scope, home] = await Promise.all([port.asks.scope(userId, me.familyId), homeOf(userId, port)]);
  const self = scope.members.find((m) => m.id === userId);
  if (!self || scope.degraded) return null;
  if (whole && !chat && mayOrder(news) && readOrders(news, home.book, groupOf)) whole = false;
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
    : mayReport(news) ? reportsOn(news, by, open, names, { last: saysPaidIt(news) ? (await port.lastSaid())?.text ?? "" : "" }) : [];
  for (const { row, note } of reported as ReturnType<typeof reportsOn>) {
    if (row.payload.notes?.some((n) => n.by === userId && (note.did ? n.did === note.did : !!note.next && n.next === note.next && !n.did))) continue; // said twice
    const next: AskRow = { ...row, payload: { ...row.payload, notes: [...row.payload.notes ?? [], note] } };
    const left = standing(next, names).left, asked = row.to_user_id === userId;
    const was = standing(row, names).left.filter((l) => l.state !== "no").map((l) => l.part);
    // A part nobody has done yet keeps the question open for them.
    let to = row.status === "done" || !left.some((l) => l.state !== "no") ? "done" as const : "delivered" as const;
    if (asked && to === "done" && !next.payload.answer && note.did) next.payload.answer = note.did;
    if (asked && !next.payload.answer && note.next && !note.cant?.length && !note.did) {
      next.payload.answer = note.next;
      to = "done";
    }
    if (!await port.asks.settle(row.id, row.status, to, { ...next.payload })) continue;
    hit.push({ row: { ...next, status: to }, was, now: left.map((l) => l.part), note });
  }
  const curOpen = open.map((r) => hit.find((h) => h.row.id === r.id)?.row ?? r);
  const takenHit: Array<{ row: AskRow; parts: string[]; had: string[] }> = [];
  for (const { row, parts: indices } of !self.minor && !chat && mayTakeOver(news) ? takesOver(news, userId, curOpen, names) : []) {
    if (row.payload.notes?.some((n) => n.by === userId && n.handed?.parts.join() === indices.join())) continue;
    const allParts = partsOf(row.payload.question ?? "", names);
    const wholeRow = allParts.length > 0 && indices.length === allParts.length;
    const picked = indices.map((i) => allParts[i].text);
    const phrases = indices.map((i) => partPhrase(allParts, i, names));
    const handedSet = new Set([...(row.payload.notes ?? []).flatMap((n) => n.handed?.parts ?? []), ...indices]);
    const allHanded = allParts.length > 0 && allParts.every((_, i) => handedSet.has(i));
    const hadYes = new Set(standing(row, names).left.filter((l) => !l.own && l.state !== "no").map((l) => l.part));
    const had = picked.filter((p) => hadYes.has(p));
    const next: AskRow = {
      ...row,
      payload: { ...row.payload, notes: [...row.payload.notes ?? [], { ...by, handed: { parts: indices, all: allHanded, of: phrases } }] },
    };
    const left = standing(next, names).left;
    const to = row.status === "done" || !left.some((l) => !l.own && l.state !== "no") ? "done" as const : "delivered" as const;
    if (row.from_user_id !== userId) {
      const qDay = LATER_WORD.exec(row.payload.question ?? "")?.[0];
      const questions = wholeRow ? [row.payload.question ?? ""] : phrases.map((p) => qDay && !LATER_WORD.test(p) ? `${p} ${qDay}` : p);
      const failed: Array<string | null> = [];
      for (const question of questions) {
        const link = wholeRow && row.payload.tasks?.length ? { day: row.payload.day, tasks: row.payload.tasks } : {};
        const payload = { free: true, question, message: question, domain: "general", from_alias: row.payload.from_alias, to_alias: name, answer: "أيوه", ...link };
        failed.push(await port.asks.insert({
          family_id: row.family_id, from_user_id: row.from_user_id, to_user_id: userId, handoff_kind: "agent_ask", payload,
          status: "done", delivered_at: by.at, done_at: by.at,
        }));
      }
      // Saved for the new person before it leaves the first: a failed save must not lose the job.
      const error = failed.find(Boolean);
      if (error) {
        console.error("[family_report] take-over not saved:", error);
        continue;
      }
    }
    if (!await port.asks.settle(row.id, row.status, to, { ...next.payload })) continue;
    takenHit.push({ row: { ...next, status: to }, parts: picked, had });
  }
  if (!hit.length && takenHit.length > 0 && !chat) {
    const myOpen = curOpen.filter((r) => r.to_user_id === userId && !takenHit.some((t) => t.row.id === r.id));
    for (const { row, note } of reportsOn(news, by, myOpen, names, { includeNext: true })) {
      if (!note.next || row.payload.notes?.some((n) => n.by === userId && n.next === note.next)) continue;
      const next: AskRow = { ...row, payload: { ...row.payload, notes: [...row.payload.notes ?? [], note] } };
      if (!await port.asks.settle(row.id, row.status, row.status === "done" ? "done" : "delivered", { ...next.payload })) continue;
      hit.push({ row: next, was: [], now: standing(next, names).left.map((l) => l.part), note });
    }
  }
  if (!hit.length && !takenHit.length) return null;

  const settled = new Map<string, AskRow>([...hit.map((h) => [h.row.id, h.row] as const), ...takenHit.map((h) => [h.row.id, h.row] as const)]);
  const all = rows.map((r) => settled.get(r.id) ?? r);
  /** Said once: a part they just said they will do is not listed again as left. */
  const isComing = (part: string, nexts: readonly string[]) => {
    const words = nexts.flatMap((n) => about(n));
    return about(part).some((w) => words.some((nw) => agree(w, nw)));
  };
  /** What still needs somebody, among [mine]. */
  const leftOf = (asker: string, mine: readonly AskRow[], coming: readonly string[] = []) => {
    const ids = new Set(mine.map((r) => r.id));
    return standing(all.filter((r) => r.from_user_id === asker), names).left.filter((l) => ids.has(l.row) && !isComing(l.part, coming))
      .map((l) => (l.state !== "no" ? SAY.left : medical(l.part) ? SAY.urgent : SAY.someone)(q(l.part)));
  };
  const uniq = (xs: Array<string | undefined>) => [...new Set(xs.filter((s): s is string => !!s))];
  const currency = /جنيه|ريال|درهم|دينار/.exec(news)?.[0], told: string[] = [];
  for (const asker of new Set([...hit.map((h) => h.row.from_user_id), ...takenHit.map((h) => h.row.from_user_id)])) {
    if (asker === userId) continue;
    const theirs = hit.filter((h) => h.row.from_user_id === asker), took = takenHit.filter((h) => h.row.from_user_id === asker);
    const first = theirs[0]?.row ?? took[0].row;
    const dids = uniq(theirs.map((h) => h.note.did));
    const opens = uniq(theirs.map((h) => h.note.open));
    const nexts = uniq(theirs.map((h) => h.note.next));
    const paidAmt = theirs.find((h) => h.note.paid)?.note.paid ?? 0;
    const lines = [
      ...dids.map(q), ...(paidAmt ? [SAY.paid(`${paidAmt}${currency ? ` ${currency}` : ""}`)] : []),
      ...opens.map((o) => SAY.open(q(o))), ...nexts.map((x) => SAY.next(q(x))),
      ...took.flatMap((t) => t.parts.map((p) => SAY.taken(q(p), name))),
      ...leftOf(asker, [...theirs.map((h) => h.row), ...took.map((t) => t.row)], nexts),
    ];
    await port.asks.notify(asker, SAY.news(name), lines.join("\n"), [
      name, ...names, ...dids, ...opens, ...nexts,
      ...theirs.flatMap((h) => h.now), ...took.flatMap((t) => t.parts),
    ]);
    told.push(first.payload.from_alias ?? scope.members.find((m) => m.id === asker)?.alias ?? SAY_FAMILY);
  }
  for (const h of hit) {
    const to = h.row.to_user_id ?? "", closed = h.was.filter((p) => !h.now.includes(p));
    if (!to || to === userId || !closed.length) continue;
    const noNeed = isWomanAsk(h.row.payload.question ?? "") ? SAY.noNeedFem : SAY.noNeed;
    await port.asks.notify(to, SAY.closed(name), closed.map((p) => noNeed(q(p))).join("\n"), [name, ...closed]);
  }
  for (const t of takenHit) {
    const to = t.row.to_user_id ?? "";
    if (!to || to === userId || !t.had.length) continue;
    const takenNoNeed = isWomanAsk(t.row.payload.question ?? "") ? SAY.takenNoNeedFem : SAY.takenNoNeed;
    await port.asks.notify(to, SAY.closed(name), t.had.map((p) => takenNoNeed(q(p), name)).join("\n"), [name, ...t.had]);
  }
  const who = joinNames(told), whatTaken = joinNames(takenHit.flatMap((t) => t.parts).map(q));
  if (!hit.length) {
    return {
      did: [], spent: null, whole, names: [...names, ...told],
      reply: told.length ? SAY.onYouTold(whatTaken, who) : SAY.onYou(whatTaken),
      executed: told.length ? [{ tool: "answer_member_agent", ok: true, summary: SAY.takenReceipt(who) }] : [],
    };
  }
  // Who was not asked hears who was told, and no more of the plan.
  const mine = hit.filter((h) => h.row.to_user_id === userId || h.row.from_user_id === userId);
  const woman = mine.some((h) => h.row.to_user_id === userId && isWomanAsk(h.row.payload.question ?? ""));
  const rest = [...new Set(mine.flatMap((h) => {
    const ids = new Set([h.row.id]);
    return standing(all.filter((r) => r.from_user_id === h.row.from_user_id), names).left
      .filter((l) => ids.has(l.row) && !isComing(l.part, h.note.next ? [h.note.next] : []))
      .map((l) => (l.state !== "no" ? SAY.left : medical(l.part) ? SAY.urgent : SAY.someone)(q(l.part)));
  }))];
  const paidHit = hit.find((h) => h.note.paid);
  const paid = paidHit?.note.paid ?? 0;
  return {
    did: [...new Set(hit.flatMap(({ row, note }) => {
      if (!note.did) return [];
      // The list may name it as it was asked for («إبر أنسولين بو بدر»), and they say «شريت علبة إبر أنسولين».
      const asked = partsOf(row.payload.question ?? "", names);
      return [note.did, ...(mayBuy(note.did) ? (note.parts ?? []).map((i) => `شريت ${asked[i].text}`) : [])];
    }))],
    reply: [told.length ? (woman ? SAY.toldFem : SAY.told)(who) : (woman ? SAY.notedFem : SAY.noted), ...rest, ...(takenHit.length ? [SAY.onYou(whatTaken)] : [])].join("\n"), whole,
    spent: paid ? { amount: paid, title: spentOn(news) || partsOf((paidHit ?? hit[0]).row.payload.question ?? "", names)[0]?.text || SAY_HOME } : null,
    executed: told.length ? [{ tool: "answer_member_agent", ok: true, summary: SAY.receipt(who) }] : [], names: [...names, ...told],
  };
}
const SAY_FAMILY = "العيلة", SAY_HOME = "مصروف البيت";
