// «إيه الخطة لبكرة؟»، «إيه اللي خلص وإيه اللي فاضل؟»: one answer from the records that are already true, with no model. Nothing is
// stored here, so the plan can never be older than what happened: the water, who answered, what was bought, what is left to buy,
// and the money after confirmed spending. Each reader gets their own records and what the home shares; a yes is not a thing done.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { dayName, moneyIn } from "../_shared/arabicText.ts";
import { loadFamilyScope } from "../_shared/familyScope.ts";
import { householdFilter } from "../_shared/household.ts";
import { tzOffsetMin } from "../_shared/or/travelCompanion.ts";
import type { AskRow } from "./execAgentAsk.ts";
import { joinNames, plain, repliesOn, sameMatter, verdictOf } from "./familyQuestion.ts";
import { openNotes } from "./homeMatter.ts";

const DAY = 86_400_000;

// ── what is asked ────────────────────────────────────────────────────────────────────────────────────────────────────
/** [day] = days from today; null = where things stand. */
export interface PlanAsk { day: number | null; money: boolean }
const OTHER_PLAN = /خط(?:ه|تي|تنا) (?:ال)?(?:اكل|دايت|رجيم|توفير|ادخار|سفر|مذاكره|دراسه|تمرين|استثمار|سداد|ديون|عيد|رمضان)|تلاجه|مخزن|مطبخ|فريزر|البيت|صيدليه|رصيد|باقه/;
const WHAT = "(?:ايه|ايش|وش|شنو|شو)";
const PLAN = new RegExp(`(?:^| )(?:${WHAT} (?:هي )?(?:ال)?(?:خطه|خطتنا)|(?:ال)?(?:خطه|خطتنا) .{0,20}${WHAT}|(?:خطه|خطتنا) (?:بكره|بكرا|النهارده|اليوم)|(?:ورانا|عندنا) ${WHAT})`);
const STANDS = new RegExp(`(?:^| )و?(?:${WHAT} (?:اللي )?(?:لسه )?(?:فاضل|باقي)|(?:فاضل|باقي|فاضلنا|فاضلي) ${WHAT}|وصلنا (?:لفين|فين|لايه)|الخطه وصلت)`);
export function planQuestion(said: string): PlanAsk | null {
  const p = plain(said);
  if (p.length > 90 || OTHER_PLAN.test(p)) return null;
  const plan = PLAN.test(p);
  if (!plan && !STANDS.test(p)) return null;
  const day = /بعد (?:بكره|بكرا)/.test(p) ? 2 : /بكره|بكرا|باجر|غدا/.test(p) ? 1 : /النهارده|اليوم/.test(p) ? 0 : null;
  return { day: plan ? day ?? 0 : day, money: /(?:^| )(?:كام|كم|فلوس|معايا|معاي)(?= |$)/.test(p) };
}

// ── what is true ─────────────────────────────────────────────────────────────────────────────────────────────────────
export interface OpenPlan { now: string[]; done: string[]; set: string[]; left: string[]; spent: number; cash: number | null; currency: string }
interface Appt { title: string; starts_at: string; status: string; for_person: string | null }
interface Errand { from_user_id: string; to_user_id: string; status: string; done_at: string | null; payload: { message?: string; plan_key?: string } | null }

const q = (s: string) => `«${s.trim().replace(/[\s.؟?]+$/, "").slice(0, 90)}»`;
const list = (names: string[], max: number) => names.length > max ? `${names.slice(0, max).join("، ")} و${names.length - max} تانيين` : names.join("، ");

/** null = a child, or somebody whose home could not be read. */
export async function loadPlan(
  sb: SupabaseClient, userId: string, i: { tz: string; day: number | null; asks: readonly AskRow[]; nowMs?: number },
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
    sb.from("zad_appointments").select("title,starts_at,status,for_person").eq("user_id", userId).neq("status", "cancelled")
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
    sb.from("zad_agent_handoffs").select("from_user_id,to_user_id,status,done_at,payload").eq("handoff_kind", "errand")
      .or(`from_user_id.eq.${userId},to_user_id.eq.${userId}`).in("status", ["pending", "delivered", "accepted", "declined", "unavailable", "done"])
      .gte("created_at", iso(nowMs - 2 * DAY)).order("created_at", { ascending: false }).limit(20),
    openNotes(sb, userId, tz, nowMs),
  ]);
  // A part that could not be read is not reported as nothing left.
  if (appts.error || shop.error || spends.error || chores.error || errands.error) return null;

  const out: OpenPlan = { now: notes, done: [], set: [], left: [], spent: 0, cash: null, currency: String((who.data as { currency?: string } | null)?.currency ?? "") };
  const money = moneyIn(out.currency), name = (id: string) => scope.members.find((m) => m.id === id)?.alias ?? "فرد من البيت";

  for (const a of (appts.data ?? []) as Appt[]) {
    const at = Date.parse(a.starts_at), when = new Date(at).toLocaleTimeString("ar-EG-u-nu-latn", { timeZone: tz, hour: "numeric", minute: "2-digit" });
    const day = i.day === null && at >= midnight(1) ? " بكرة" : "", line = `${q(a.title)}${a.for_person ? ` (${a.for_person})` : ""}${day} الساعة ${when}`;
    if (a.status === "done") out.done.push(line);
    // Its hour passed and nobody said how it went: asked about, never called missed.
    else if (at < nowMs) out.left.push(`${line}: عدّى ميعاده، حصل؟`);
    else out.set.push(line);
  }
  const matters: AskRow[] = [];
  for (const r of i.asks) if (!matters.some((m) => sameMatter(m.payload.question ?? "", r.payload.question ?? ""))) matters.push(r);
  for (const m of matters.slice(0, 4)) {
    const people = repliesOn(i.asks, m.payload.question ?? "");
    const yes = people.filter((p) => p.answer && verdictOf(p.answer) === "yes"), no = people.filter((p) => p.answer && !yes.includes(p));
    const waiting = people.filter((p) => !p.answer).map((p) => p.name);
    const words = [...yes, ...no].map((p) => `${p.name} «${p.answer}»`);
    const line = `${q(m.payload.question ?? "")}: ${[...words, ...(waiting.length ? [`مستنيين رد ${joinNames(waiting)}`] : [])].join("، ")}`;
    (yes.length ? out.set : out.left).push(yes.length || !words.length ? line : `${line}، ولسه محدش أكّد`);
  }
  for (const e of (errands.data ?? []) as Errand[]) {
    const mine = e.to_user_id === userId, what = q((e.payload?.message ?? "").split("\n").slice(-1)[0].replace(/^- /, ""));
    if (what === "«»") continue;
    // A part of a day plan is «done» from the moment it is agreed to, so it is only agreed.
    if (e.status === "done" && !e.payload?.plan_key) out.done.push(mine ? what : `${what} (${name(e.to_user_id)})`);
    else if (e.status === "done" || e.status === "accepted") out.set.push(mine ? `${what}: عليك` : `${what}: ${name(e.to_user_id)} وافق، ومستنيين تأكيده`);
    else if (/declined|unavailable/.test(e.status)) { if (!mine) out.left.push(`${what}: ${name(e.to_user_id)} مش هيقدر، محتاج حد تاني`); }
    else out.left.push(mine ? `${what}: مستني ردك على ${name(e.from_user_id)}` : `${what}: مستنيين رد ${name(e.to_user_id)}`);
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
  return out;
}

// ── what is said ─────────────────────────────────────────────────────────────────────────────────────────────────────
const block = (title: string, lines: readonly string[]) => lines.length ? [`${title}\n${lines.map((l) => `- ${l}`).join("\n")}`] : [];

/** null = nothing is known, and the model may still know the plan from the conversation. */
export function planText(ask: PlanAsk, plan: OpenPlan, today: string): string | null {
  if (!plan.now.length && !plan.done.length && !plan.set.length && !plan.left.length) return null;
  const money = moneyIn(plan.currency), date = new Date(Date.parse(`${today}T12:00:00Z`) + (ask.day ?? 0) * DAY);
  const name = ["النهارده", "بكرة", "بعد بكرة"][ask.day ?? 0], later = (ask.day ?? 0) > 0;
  const head = ask.day === null ? [] : [`${name}، ${date.toLocaleDateString("ar-EG", { timeZone: "UTC", weekday: "long" })} ${dayName(date.toISOString().slice(0, 10))}:`];
  const cash = plan.cash !== null ? `معاك كاش ${money(plan.cash)}${plan.spent ? ` بعد اللي اتدفع` : ""}.`
    : ask.money ? "الكاش اللي معاك مش متسجل عندي، قولّي معاك كام وأحسبه." : null;
  const text = [
    ...head, ...block("خد بالك:", plan.now), ...(later ? [] : block("خلص:", plan.done)), ...block("مترتب:", plan.set), ...block("لسه فاضل:", plan.left),
    ...(!plan.left.length && ask.day === null ? ["مفيش حاجة فاضلة متسجلة عندي."] : []), ...(cash ? [cash] : []),
  ];
  return text.join("\n");
}

/** For both prompts: the same facts, when the message may change the plan or asks about it in other words. */
const TOUCHES = /خطه|بكره|بكرا|النهارده|فاضل|نعمل|اعمل|نتصرف|هيوصل|مش هقدر|ميزاني/;
export const touchesPlan = (said: string): boolean => TOUCHES.test(plain(said));
export function planBlock(plan: OpenPlan): string {
  const lines = [...plan.now, ...plan.set.map((l) => `مترتب: ${l}`), ...plan.left.map((l) => `فاضل: ${l}`), ...plan.done.map((l) => `خلص: ${l}`)].slice(0, 12);
  return lines.length < 2 ? "" : "\n=== الخطة المفتوحة (حقايق من السجلات) ===\n" + lines.map((l) => `- ${l}\n`).join("") +
    "لو رسالته عن الخطة: اقترح للّي فاضل بس، وماتعيدش اللي خلص، وماتقولش على حاجة «خلصت» وهي مش مكتوبة خلص. الدوا والدكتور مايتأجلوش. حد اعتذر: دوّر على بديل من غير لوم ومن غير ما تقول السبب.\n=== نهاية الخطة ===\n";
}

// ── «لسه ماجبتش دوا ماما»، «جبت دوا ماما» ────────────────────────────────────────────────────────────────────────────
export interface BuyStep { tool: "add_shopping_item" | "complete_shopping_item"; input: Record<string, unknown>; line: string }
const NOT_YET = /(?:^|\s)(?:ما\s?|م)(?:جبت|جبنا|اشتريت|اشترينا)(?:و?ش)?\s+(\S.{1,38})$/;
const GOT = /(?:^|\s)[وف]?(?:خلاص\s+)?(?:جبت|جبنا|اشتريت|اشترينا)\s+(\S.{1,60})$/;
const VAGUE = /^(?:حاجه|اي حاجه|ده|دي|كل حاجه|اللي|له|لها|لهم|سيره|فلوس)(?= |$)/;
/** What the sentence opens or closes on the home's list. [open] = its items now. */
export function buySteps(said: string, open: readonly string[]): BuyStep[] {
  if (/[؟?]/.test(said) || said.length > 300) return [];
  const steps: BuyStep[] = [];
  for (const raw of said.split(/[،,.؛;!\n]|\s(?=بس\s)/)) {
    const clause = raw.trim().replace(/\s+لسه$/, "").trim(), missing = /(?:^|\s)لسه(?:\s|$)/.test(raw) ? NOT_YET.exec(clause)?.[1].trim() : undefined;
    const same = (item: string) => open.find((o) => plain(o) === plain(item));
    if (missing && !VAGUE.test(plain(missing)) && !same(missing)) {
      steps.push({ tool: "add_shopping_item", input: { item_name: missing, quantity: 1 }, line: `حطيت «${missing}» على قايمة شرا البيت.` });
    }
    const got = missing ? undefined : GOT.exec(clause)?.[1];
    const item = got && open.filter((o) => ` ${plain(got)} `.includes(` ${plain(o)} `)).sort((a, b) => b.length - a.length)[0];
    if (item) steps.push({ tool: "complete_shopping_item", input: { item_name: item }, line: `شطبت «${item}» من قايمة الشرا.` });
  }
  return steps.slice(0, 3);
}
export const mayBuy = (said: string): boolean => /(?:جبت|جبنا|اشتريت|اشترينا)/.test(said);
