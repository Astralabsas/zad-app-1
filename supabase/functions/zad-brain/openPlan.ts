// «إيه الخطة لبكرة؟»، «إيه اللي خلص وإيه اللي فاضل؟»: one answer from the records that are already true, with no model. Nothing is
// stored here, so the plan can never be older than what happened: the water, who answered, what was bought, what is left to buy,
// and the money after confirmed spending. Each reader gets their own records and what the home shares; a yes is not a thing done.
import { type Answer, lastAnswers, type TaskState, taskState } from "./taskState.ts";
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { dayName, moneyIn } from "../_shared/arabicText.ts";
import { loadFamilyScope } from "../_shared/familyScope.ts";
import { householdFilter } from "../_shared/household.ts";
import { productFamilyOf } from "../_shared/productKind.ts";
import { tzOffsetMin } from "../_shared/or/travelCompanion.ts";
import type { AskRow } from "./execAgentAsk.ts";
import { normalizeDigits } from "./fastPath.ts";
import { about, agree, joinNames, plain, repliesOn, sameMatter, verdictOf } from "./familyQuestion.ts";
import { AT_A_TIME, medical, standing, workSaid } from "./familyWork.ts";
import { openNotes } from "./homeMatter.ts";
import { oneTrip, tripLine } from "./oneTrip.ts";

const DAY = 86_400_000;
/** Asked this long ago and nobody said how it went: asked about, never called not done. shortcut: the hour in the words is not read. */
const QUIET = 4 * 3_600_000;
const LATER_DAY = /(?:^| )[وفلب]?(?:بكره|بكرا|باجر|غدا)(?= |$)/;

/** How long ago [r] went quiet; 0 or less = not yet. */
export const quietFor = (r: AskRow, nowMs: number): number =>
  nowMs - Date.parse(r.payload.notes?.at(-1)?.at ?? r.created_at) - QUIET - (LATER_DAY.test(plain(r.payload.question ?? "")) ? DAY : 0);

// ── what is asked ────────────────────────────────────────────────────────────────────────────────────────────────────
/** [day] = days from today; null = where things stand. */
/** [of] = the amount the question itself names («كم باقي من ال٢٥٠»), used when no cash is recorded. */
export interface PlanAsk { day: number | null; money: boolean; of?: number }
const WHAT = "(?:ايه|ايش|وش|شنو|شو)";
const PLAN = new RegExp(`(?:^| )(?:${WHAT} (?:هي )?(?:ال)?(?:خطه|خطتنا)|(?:ال)?(?:خطه|خطتنا) .{0,20}${WHAT}|(?:خطه|خطتنا) (?:بكره|بكرا|النهارده|اليوم))`);
/** «عندنا إيه» alone is what there is to eat: it needs its day. */
const AHEAD = new RegExp(`(?:^| )(?:(?:ورانا|عندنا) ${WHAT}|${WHAT} (?:اللي )?(?:ورانا|عندنا))`);
const STANDS = new RegExp(`(?:^| )و?(?:${WHAT} (?:اللي )?(?:لسه )?(?:فاضل|باقي)|(?:فاضل|باقي|فاضلنا|فاضلي) ${WHAT}|وصلنا (?:لفين|فين|لايه)|(?:وين|فين) وصلنا|الخطه وصلت|${WHAT} (?:اللي )?(?:خلص|اتعمل)|خلصنا كل (?:شي|حاجه))`);
const A_DAY = /(?:^| )ل?(?:بكره|بكرا|باجر|النهارده|اليوم)(?= |$)/;
const MONEY = /(?:^| )و?(?:كام|كم|(?:ال)?فلوس|(?:ال)?بيزات|معايا|معاي|معانا|معنا)(?= |$)/;
/** Every word must be one of these: «فاضل إيه من المرتب» and «عندنا إيه ناكله» ask about something else. */
const PLAN_WORD = new RegExp(
  `^[وف]?(?:${WHAT}|هي|هو|اللي|لسه|للحين|خلص|خلصت|خلصنا|اتعمل|فاضل|فاضلنا|فاضلي|باقي|بقي|الباقي|المتبقي|(?:ال)?خطه|خطتنا|(?:ال)?جديده|بتاعه|بتاعت|من|في|ل|ل?(?:بكره|بكرا|باجر|النهارده|اليوم)|لليوم|للنهارده|بعد|دلوقتي|الحين|الحينه|` +
    `ورانا|عندنا|عندكم|علينا|عليا|عليه|نعمله|يتعمل|وصلنا|وصلت|لفين|فين|لايه|وين|مين|منو|كام|كم|(?:ال)?فلوس|(?:ال)?بيزات|كاش|معايا|معاي|معانا|معنا|ويانا|لنا|لينا|صرفنا|اتصرف|انصرف|دفعنا|طب|طيب|زين|تمام|بس|زاد|يا|قولي|قوليلي|طمني|طمنيني|عطني|عطنا|اعطني|اعطنا|اديني|ادينا|لخص|لخصلي|لخصيلي|(?:ال)?زبده|(?:ال)?خلاصه|الاخر|بالضبط|كده|كل|شي|حاجه|تاني|` +
    `قبل|(?:ال)?(?:ساعه|صبح|ضهر|ظهر|عصر|مغرب|عشا)|ونص|(?:ال)?\\d+|جنيه|ريال|درهم|دينار)$`,
);
export function planQuestion(said: string): PlanAsk | null {
  const p = plain(said);
  if (p.length > 160 || !p.split(" ").every((w) => PLAN_WORD.test(w))) return null;
  const plan = PLAN.test(p) || (AHEAD.test(p) && (A_DAY.test(p) || /ورانا/.test(p)));
  if (!plan && !STANDS.test(p)) return null;
  const day = /بعد (?:بكره|بكرا)/.test(p) ? 2 : /بكره|بكرا|باجر|غدا/.test(p) ? 1 : /النهارده|اليوم/.test(p) ? 0 : null;
  const money = MONEY.test(p), of = money ? Number(/(?:^| )من (?:ال ?)?(\d+)(?= |$)/.exec(normalizeDigits(p))?.[1] ?? 0) : 0;
  return { day: plan ? day ?? 0 : day, money, ...(of ? { of } : {}) };
}
/** «وش صار على الثياب والمكيف وكم باقي من ال١٨٠٠؟»: where it stands, by the name of what was asked at home. */
const HAPPENED = new RegExp(`(?:^| )[وف]?${WHAT} (?:اللي )?(?:صار|حصل|تم)(?= |$)`);
export const mayAskAbout = (said: string): boolean => said.length <= 160 && (HAPPENED.test(plain(said)) || STANDS.test(plain(said)));
export function planQuestionAbout(said: string, asks: readonly AskRow[]): PlanAsk | null {
  if (!mayAskAbout(said)) return null;
  const p = plain(said), extra = p.split(" ").filter((w) => !PLAN_WORD.test(w) && !/^(?:صار|حصل|تم|علي|مع|عن|ب?موضوع)$/.test(w));
  const known = asks.flatMap((r) => about(r.payload.question ?? "")), named = about(extra.join(" "));
  return named.length && named.every((w) => known.some((k) => agree(k, w))) ? { day: null, money: MONEY.test(p) } : null;
}

// ── what is true ─────────────────────────────────────────────────────────────────────────────────────────────────────
export interface OpenPlan { now: string[]; done: string[]; set: string[]; left: string[]; spent: number; cash: number | null; currency: string;
  /** What others at home paid out of the same money since it was last counted: [sure] = they confirmed it in their own books. */
  home?: Array<{ name: string; amount: number; sure: boolean }>;
  /** One offer: somebody already going out could bring what nobody has. */
  trip?: string;
  /** How an errand line stands, by "bucket:position" (done:0, left:2), so identical lines stay apart; [alt] = what to do about a «cant» (no reason, ever). */
  states?: Record<string, { state: TaskState; alt?: string }>;
}
interface Appt { title: string; starts_at: string; status: string; for_person: string | null; place_label?: string | null }
interface Errand { id: string; from_user_id: string; to_user_id: string; status: string; done_at: string | null; said?: Answer | null; payload: { message?: string; plan_key?: string } | null }

/** A «cant» is never explained; the offer is the one dayChange makes when nobody else is free (CANT_NOBODY_WORDS). */
const CANT_ALT = "نشوف حد تاني ياخده، أو نشيله من الخطة";
const q = (s: string) => `«${s.trim().replace(/[\s.؟?]+$/, "").slice(0, 90)}»`;
const list = (names: string[], max: number) => names.length > max ? `${names.slice(0, max).join("، ")} و${names.length - max} تانيين` : names.join("، ");

/** null = a child, or somebody whose home could not be read. */
export async function loadPlan(
  sb: SupabaseClient, userId: string, i: { tz: string; day: number | null; asks: readonly AskRow[]; nowMs?: number; of?: number },
): Promise<OpenPlan | null> {
  const { tz, nowMs = Date.now() } = i, scope = await loadFamilyScope(sb, userId);
  if (scope.degraded || scope.members.find((m) => m.id === userId)?.minor) return null;
  const midnight = (add: number) => {
    const at = Date.parse(`${new Date(nowMs).toLocaleDateString("en-CA", { timeZone: tz })}T00:00:00Z`) + add * DAY;
    return at - tzOffsetMin(new Date(at), tz) * 60_000;
  };
  const iso = (ms: number) => new Date(ms).toISOString(), today = iso(midnight(0));
  // «إيه اللي فاضل؟» looks at today and tomorrow.
  const from = midnight(i.day ?? 0), to = midnight((i.day ?? 1) + 1);
  const [appts, shop, spends, cash, who, chores, errands, notes] = await Promise.all([
    sb.from("zad_appointments").select("title,starts_at,status,for_person,place_label").eq("user_id", userId).neq("status", "cancelled")
      .gte("starts_at", iso(from)).lt("starts_at", iso(to)).order("starts_at").limit(20),
    sb.from("zad_shopping_list").select("item_name").or(householdFilter(userId, scope.familyId)).eq("is_purchased", false)
      .order("created_at", { ascending: false }).limit(60),
    sb.from("zad_transactions").select("title,amount").eq("user_id", userId).eq("txn_kind", "expense").gte("created_at", today)
      .order("created_at", { ascending: false }).limit(100),
    sb.rpc("zad_cash_balance", { p_user: userId }),
    sb.from("zad_users").select("currency").eq("id", userId).maybeSingle(),
    scope.familyId
      ? sb.from("family_chores").select("title,is_completed,completed_at,response_status").eq("family_id", scope.familyId).eq("assigned_to", userId)
        .or(`is_completed.eq.false,completed_at.gte.${today}`).order("created_at", { ascending: false }).limit(20)
      : { data: [], error: null },
    sb.from("zad_agent_handoffs").select("id,from_user_id,to_user_id,status,done_at,payload").eq("handoff_kind", "errand")
      .or(`from_user_id.eq.${userId},to_user_id.eq.${userId}`).in("status", ["pending", "delivered", "accepted", "declined", "unavailable", "done"])
      .gte("created_at", iso(nowMs - 2 * DAY)).order("created_at", { ascending: false }).limit(20),
    openNotes(sb, userId, tz, nowMs),
  ]);
  // A part that could not be read is not reported as nothing left.
  if (appts.error || shop.error || spends.error || chores.error || errands.error) return null;

  const out: OpenPlan = { now: notes, done: [], set: [], left: [], spent: 0, cash: null, currency: String((who.data as { currency?: string } | null)?.currency ?? "") };
  const money = moneyIn(out.currency), name = (id: string) => scope.members.find((m) => m.id === id)?.alias ?? "فرد من البيت";

  const coming: Array<{ line: string; title: string; hour: number }> = [];
  for (const a of (appts.data ?? []) as Appt[]) {
    const at = Date.parse(a.starts_at), when = new Date(at).toLocaleTimeString("ar-EG-u-nu-latn", { timeZone: tz, hour: "numeric", minute: "2-digit" });
    const place = a.place_label && !plain(a.title).includes(plain(a.place_label)) ? ` (${a.place_label})` : "";
    const day = i.day === null && at >= midnight(1) ? " بكرة" : "", line = `${q(a.title)}${place}${a.for_person ? ` (${a.for_person})` : ""}${day} الساعة ${when}`;
    if (a.status === "done") out.done.push(line);
    // Its hour passed and nobody said how it went: asked about, never called missed.
    else if (at < nowMs) out.left.push(`${line}: عدّى ميعاده، حصل؟`);
    else {
      const hour = Number(new Date(at).toLocaleTimeString("en-GB", { timeZone: tz, hour: "2-digit", hour12: false }).slice(0, 2)) % 12 || 12;
      coming.push({ line, title: a.title, hour });
      out.set.push(line);
    }
  }
  // The visit and the job of taking somebody to it are one thing: the job says who, so it is the line that stays.
  const jobs: string[] = [];
  const mine = i.asks.filter((r) => r.from_user_id === userId), names = scope.members.map((m) => m.alias), now = standing(mine, names);
  const matters: AskRow[] = [];
  const quiet = (r: AskRow) => quietFor(r, nowMs) > 0;
  for (const r of mine) if (!r.payload.notes?.length && !matters.some((m) => sameMatter(m.payload.question ?? "", r.payload.question ?? ""))) matters.push(r);
  const trip = oneTrip(mine, names, (id) => !!scope.members.find((m) => m.id === id)?.minor, quiet);
  if (trip) out.trip = tripLine(trip);
  out.done.push(...now.did.map((d) => `${d.name}: ${q(d.text)}`));
  for (const m of matters.slice(0, 4)) {
    const same = mine.filter((r) => sameMatter(r.payload.question ?? "", m.payload.question ?? ""));
    // Done by somebody else, or taken over by a later question.
    if (!now.left.some((l) => same.some((r) => r.id === l.row))) continue;
    const people = repliesOn(same, m.payload.question ?? "");
    const isYes = (ans: string) => {
      const v = verdictOf(ans);
      return v === "yes" || (v === null && workSaid(ans).some((s) => s.kind === "next" && AT_A_TIME(s.text)));
    };
    const yes = people.filter((p) => p.answer && isYes(p.answer)), no = people.filter((p) => p.answer && !yes.includes(p));
    const waiting = people.filter((p) => !p.answer).map((p) => p.name);
    const words = [...yes, ...no].map((p) => `${p.name} «${p.answer}»`);
    const line = `${q(m.payload.question ?? "")}: ${[...words, ...(waiting.length ? [`مستنيين رد ${joinNames(waiting)}`] : [])].join("، ")}`;
    if ((yes.length || waiting.length) && quiet(m)) {
      out.left.push(`${line}، حصل؟`);
      continue;
    }
    if (!yes.length && !waiting.length && medical(m.payload.question ?? "")) out.now.push(`${line}. محتاج حد تاني دلوقتي، ومايتأجلش`);
    else (yes.length ? out.set : out.left).push(yes.length || !words.length ? line : `${line}، ولسه محدش أكّد`);
    if (yes.length) jobs.push(line.split("»")[0]);
  }
  for (const l of now.left) {
    const r = mine.find((r) => r.id === l.row), who = r?.payload.to_alias ?? "فرد من البيت";
    if (!r?.payload.notes?.length) continue;
    const rNext = r.payload.notes.findLast((n) => n.by === r.to_user_id && n.next && now.next.some((x) => x.text === n.next))?.next;
    const rLeft = now.left.filter((x) => x.row === l.row && !x.own && x.state !== "no");
    if (
      rNext && !l.own && l.state !== "no" && !quiet(r) &&
      (about(l.part).some((w) => about(rNext).some((nw) => agree(w, nw))) || rLeft.length === 1)
    ) continue;
    if (l.own) out.set.push(`${q(l.part)}: عليك`);
    else if (l.state === "no") (medical(l.part) ? out.now : out.left).push(`${q(l.part)}: محتاج حد تاني${medical(l.part) ? " دلوقتي، ومايتأجلش" : ""}`);
    else if (quiet(r)) out.left.push(`${q(l.part)}: ${who}، حصل؟`);
    else (l.state === "yes" ? out.set : out.left).push(l.state === "yes" ? `${q(l.part)}: أيوه من ${who}` : `${q(l.part)}: لسه على ${who}`);
    if (l.state === "yes" && !quiet(r)) jobs.push(q(l.part));
  }
  const covers = (job: string, a: { title: string; hour: number }) => {
    const said = about(job), title = about(a.title);
    return title.length > 0 && title.every((w) => said.some((x) => agree(w, x))) && new RegExp(`(?<![\\d:])${a.hour}(?!\\d)`).test(plain(job));
  };
  const twice = new Set(coming.filter((a) => jobs.some((j) => covers(j, a))).map((a) => a.line));
  out.set = out.set.filter((l) => !twice.has(l));
  out.set.push(...now.next.map((n) => `${n.name}: ${q(n.text)}`));
  out.left.push(...now.open.map((o) => `لسه مش محلول: ${q(o.text)}`));
  const onMe = i.asks.filter((r) => r.to_user_id === userId && r.from_user_id !== userId);
  for (const l of standing(onMe, names).left) {
    const r = onMe.find((r) => r.id === l.row);
    if (l.state !== "no" && r) out.left.push(`${q(l.part)}: ${r.payload.answer || r.payload.notes?.length ? "عليك، طلب" : "مستني ردك على"} ${r.payload.from_alias ?? name(r.from_user_id)}`);
  }
  const said = await lastAnswers(sb, ((errands.data ?? []) as Errand[]).map((e) => e.id));
  for (const e of (errands.data ?? []) as Errand[]) {
    e.said = said.get(e.id);
    const mine = e.to_user_id === userId, what = q((e.payload?.message ?? "").split("\n").slice(-1)[0].replace(/^- /, ""));
    if (what === "«»") continue;
    // A part of a day plan is «done» from the moment it is agreed to, so it is only agreed.
    const st = taskState(e), at = { done: out.done.length, set: out.set.length, left: out.left.length };
    if (st === "done") out.done.push(mine ? what : `${what} (${name(e.to_user_id)})`);
    else if (taskState(e) === "not_yet" || taskState(e) === "partial") {
      out.left.push(`${what}: ${taskState(e) === "partial" ? "اتعمل جزء منها، والباقي لسه" : "لسه"}${mine ? " عليك" : ` على ${name(e.to_user_id)}`}`);
    } else if (e.status === "done" || e.status === "accepted") out.set.push(mine ? `${what}: عليك` : `${what}: أيوه من ${name(e.to_user_id)}، ومستنيين التأكيد`);
    else if (st === "cant" || e.status === "unavailable") { if (!mine) out.left.push(`${what}: ${name(e.to_user_id)} اعتذر، ومحتاج حد تاني`); }
    else out.left.push(mine ? `${what}: مستني ردك على ${name(e.from_user_id)}` : `${what}: مستنيين رد ${name(e.to_user_id)}`);
    // Keyed by bucket and position, so two identical lines keep their own state.
    const b = out.done.length > at.done ? "done" : out.set.length > at.set ? "set" : out.left.length > at.left ? "left" : undefined;
    if (b) (out.states ??= {})[`${b}:${at[b]}`] = { state: st, ...(st === "cant" ? { alt: CANT_ALT } : {}) };
  }
  for (const c of (chores.data ?? []) as Array<{ title: string; is_completed: boolean; response_status: string | null }>) {
    if (c.is_completed) out.done.push(q(c.title));
    else if (c.response_status !== "rejected") out.left.push(`${q(c.title)}: عليك`);
  }
  const buy = [...new Set(((shop.data ?? []) as Array<{ item_name: string }>).map((r) => r.item_name))];
  if (buy.length) out.left.push(`يتشتري: ${list(buy, 5)}`);

  const paid = (spends.data ?? []) as Array<{ title: string; amount: number }>;
  out.spent = paid.reduce((n, r) => n + Number(r.amount), 0);
  if (paid.length) out.done.push(`اتدفع النهارده ${money(out.spent)}: ${list(paid.map((r) => paid.length > 1 ? `${r.title} ${money(Number(r.amount))}` : r.title), 4)}`);
  const inHand = Number(cash.data);
  if (!cash.error && Number.isFinite(inHand) && inHand > 0) out.cash = inHand;
  const others = now.paid.filter((p) => p.by !== userId);
  const named = out.cash === null && !cash.error && !!i.of && i.of > out.spent;
  if (named) out.cash = i.of! - out.spent;
  if (out.cash !== null && others.length) {
    const since = others.map((p) => p.at).sort()[0];
    const [counted, books] = await Promise.all([
      sb.from("zad_transactions").select("created_at").eq("user_id", userId).like("title", "تسوية كاش%").order("created_at", { ascending: false }).limit(1),
      sb.from("zad_transactions").select("user_id,amount,created_at").in("user_id", [...new Set(others.map((p) => p.by))]).eq("txn_kind", "expense").gte("created_at", since).limit(200),
    ]);
    const from = named ? Date.parse(since) : Date.parse(((counted.data ?? []) as Array<{ created_at: string }>)[0]?.created_at ?? ""), rows = [...(books.data ?? []) as Array<{ user_id: string; amount: number; created_at: string }>];
    // Money nobody counted today is the reader's own pocket, and a relative's payment is not taken out of it.
    if (from > nowMs - 2 * DAY) {
      out.home = others.filter((p) => named || Date.parse(p.at) > from).map((p) => {
        const at = rows.findIndex((r) => r.user_id === p.by && Number(r.amount) === p.amount && Date.parse(r.created_at) >= from);
        if (at >= 0) rows.splice(at, 1);
        return { name: p.name, amount: p.amount, sure: at >= 0 };
      });
    }
  }
  return out;
}

// ── what is said ─────────────────────────────────────────────────────────────────────────────────────────────────────
const block = (title: string, lines: readonly string[]) => lines.length ? [`${title}\n${lines.map((l) => `- ${l}`).join("\n")}`] : [];

export function moneyLine(plan: OpenPlan, asked: boolean): string | null {
  const money = moneyIn(plan.currency);
  const sure = plan.home?.filter((p) => p.sure) ?? [], said = plan.home?.filter((p) => !p.sure) ?? [];
  const sum = (l: typeof sure) => l.reduce((n, p) => n + p.amount, 0), each = (l: typeof sure) => l.map((p) => `${p.name} ${money(p.amount)}`).join("، ");
  return plan.cash !== null && plan.home?.length
    ? [
      sure.length ? `معاكم ${money(plan.cash)}، اتدفع ${money(sum(sure))} (${each(sure)})، فاضل ${money(plan.cash - sum(sure))}.` : `معاكم ${money(plan.cash)}.`,
      ...(said.length ? [`اتقال إنه اتدفع ولسه مااتأكدش: ${each(said)}. لو اتأكد يبقى فاضل ${money(plan.cash - sum(sure) - sum(said))}.`] : []),
    ].join(" ")
    : plan.cash !== null ? `معاك كاش ${money(plan.cash)}${plan.spent ? ` بعد اللي اتدفع` : ""}.`
    : asked ? "الكاش اللي معاك مش متسجل عندي، قولّي معاك كام وأحسبه." : null;
}

/** null = nothing is known, and the model may still know the plan from the conversation. */
export function planText(ask: PlanAsk, plan: OpenPlan, today: string): string | null {
  if (!plan.now.length && !plan.done.length && !plan.set.length && !plan.left.length) return null;
  const date = new Date(Date.parse(`${today}T12:00:00Z`) + (ask.day ?? 0) * DAY);
  const name = ["النهارده", "بكرة", "بعد بكرة"][ask.day ?? 0], later = (ask.day ?? 0) > 0;
  const head = ask.day === null ? [] : [`${name}، ${date.toLocaleDateString("ar-EG", { timeZone: "UTC", weekday: "long" })} ${dayName(date.toISOString().slice(0, 10))}:`];
  const cash = moneyLine(plan, ask.money);
  const text = [
    ...head, ...block("خد بالك:", plan.now), ...(later ? [] : block("خلص:", plan.done)), ...block("مترتب:", plan.set), ...block("لسه فاضل:", plan.left),
    ...(!plan.left.length && !plan.set.length && ask.day === null ? ["مفيش حاجة فاضلة متسجلة عندي."] : []), ...(cash ? [cash] : []), ...(plan.trip && !later && !ask.money ? [plan.trip] : []),
  ];
  return text.join("\n");
}

/** For both prompts: the same facts, when the message may change the plan or asks about it in other words. */
const TOUCHES = new RegExp(
  "خطه|بكره|بكرا|باجر|النهارده|اليوم|فاضل|باقي|بقي|نعمل|اعمل|نتصرف|هيوصل|مش هقدر|ميزاني|خلصنا|طمن(?:ي|ون|وا)|(?:وش|شو|شنو|ايه اللي) (?:صار|حصل)|" +
    "[هب]?[نا]?لحق|[هب]?[يت]?كفي|(?:مين|منو) (?:اللي )?[هبي]|يقصر|(?:فلوس|بيزات|مبلغ|كاش)(?= |$)",
);
export const touchesPlan = (said: string): boolean => TOUCHES.test(plain(said));
export function planBlock(plan: OpenPlan): string {
  const lines = [...plan.now, ...plan.set.map((l) => `مترتب: ${l}`), ...plan.left.map((l) => `فاضل: ${l}`), ...plan.done.map((l) => `خلص: ${l}`)].slice(0, 12);
  return lines.length < 2 ? "" : "\n=== الخطة المفتوحة (حقايق من السجلات) ===\n" + lines.map((l) => `- ${l}\n`).join("") +
    (plan.trip ? `- ${plan.trip}\n` : "") +
    "لو رسالته عن الخطة: اقترح للّي فاضل بس، وماتعيدش اللي خلص، وماتقولش على حاجة «خلصت» وهي مش مكتوبة خلص. الدوا والدكتور مايتأجلوش. حد اعتذر: دوّر على بديل من غير لوم ومن غير ما تقول السبب.\n=== نهاية الخطة ===\n";
}

// ── «لسه ماجبتش دوا ماما»، «جبت دوا ماما» ────────────────────────────────────────────────────────────────────────────
export interface BuyStep { tool: "add_shopping_item" | "complete_shopping_item"; input: Record<string, unknown>; line: string }
const BOUGHT = "(?:جبت|جبنا|ا?شتريت|ا?شترينا|شريت|شرينا)";
const NOT_YET = new RegExp(`(?:^|\\s)(?:ما\\s?|م)${BOUGHT}(?:و?ش)?\\s+(\\S.{1,38})$`);
/** «جبت» opens the clause, or follows the way there: «لو جبت»، «ياريتني جبت»، «كنت جبت» are not a thing bought. */
const GOT = new RegExp(
  `^(?:(?:انا|احنا|خلاص|ايوه|اه|تمام|الحمدلله|الحمد لله|النهارده|اليوم|دلوقتي|طب|طيب) )*(?:(?:روحت|رحت|رحنا|نزلت|نزلنا|عديت|مريت|خرجت|رجعت)(?: \\S+){0,4}? )?[وف]?${BOUGHT} (.+)$`,
);
const NOT_THIS_TIME = /(?:^| )[وف]?(?:امبارح|امس|زمان|قبل كده|غلط|بايظه?|فاسده?|خربانه?|منتهيه?)(?= |$)/;
/** From here on it is about what was not bought: «جبت كل حاجة غير اللبن»، «جبت لبن ومالقيتش عيش». */
const EXCEPT = /(?:^| )[وف]?(?:غير|الا|ماعدا|بدل|مش|ما|لسه|ناقص|فاضل|نسيت|مفيش|ما?\S{3,}ش)(?= |$).*$/;
const RELATIVE = "(?:ماما|بابا|تيته|تيتا|جدو|امي|ابويا|ابوي|جدتي|جدي|جوزي|زوجي|مراتي|زوجتي|ابني|بنتي|اخويا|اخوي|اختي|العيال|الولاد)";
/** What a medicine is for is nobody else's business, and this list is the whole home's: only whose it is. */
const MEDICINE = new RegExp(`^(?:ال)?(?:دوا|علاج)(?: ${RELATIVE})?$`);
const known = (item: string) => MEDICINE.test(plain(item)) || productFamilyOf(item) !== null;
const words = (s: string) => plain(s).split(" ").map((w) => w.replace(/^ال(?=.{2})/, ""));
/** What the sentence opens or closes on the home's list. [open] = its items now. */
export function buySteps(said: string, open: readonly string[]): BuyStep[] {
  if (/[؟?]/.test(said) || said.length > 300) return [];
  const steps: BuyStep[] = [];
  for (const raw of said.split(/[،,.؛;!\n]|\s(?=بس\s)/)) {
    const clause = raw.trim().replace(/\s+لسه$/, "").trim(), missing = /(?:^|\s)لسه(?:\s|$)/.test(raw) ? NOT_YET.exec(clause)?.[1].trim() : undefined;
    if (missing) {
      const items = missing.split(/\s+و(?=\S)/);
      for (const item of items.every(known) ? items : []) {
        if (open.some((o) => words(o).join(" ") === words(item).join(" "))) continue;
        steps.push({ tool: "add_shopping_item", input: { item_name: item, quantity: 1 }, line: `حطيت «${item}» على قايمة شرا البيت.` });
      }
      continue;
    }
    const got = GOT.exec(plain(clause))?.[1];
    if (!got || NOT_THIS_TIME.test(got)) continue;
    const left = words(got.replace(EXCEPT, ""));
    // The longest name first: «دوا ماما» closes that and not «دوا» too.
    for (const item of open.toSorted((a, b) => b.length - a.length)) {
      const name = words(item);
      const at = left.findIndex((_, i) => name.every((w, k) => left[i + k] === w || (k === 0 && left[i]?.replace(/^و(?:ال)?/, "") === w)));
      if (at < 0) continue;
      left.splice(at, name.length, ...name.map(() => "\0"));
      steps.push({ tool: "complete_shopping_item", input: { item_name: item }, line: `شطبت «${item}» من قايمة الشرا.` });
    }
  }
  return steps.filter((s, i) => steps.findIndex((o) => o.line === s.line) === i).slice(0, 5);
}
export const mayBuy = (said: string): boolean => new RegExp(BOUGHT).test(said);
