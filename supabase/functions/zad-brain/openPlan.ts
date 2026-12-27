// «إيه الخطة لبكرة؟»، «إيه اللي خلص وإيه اللي فاضل؟»: one answer from the records that are already true, with no model. Nothing is
// stored here, so the plan can never be older than what happened: the water, who answered, what was bought, what is left to buy,
// and the money after confirmed spending. Each reader gets their own records and what the home shares; a yes is not a thing done.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { dayName, moneyIn } from "../_shared/arabicText.ts";
import { loadFamilyScope } from "../_shared/familyScope.ts";
import { householdFilter } from "../_shared/household.ts";
import { productFamilyOf } from "../_shared/productKind.ts";
import { tzOffsetMin } from "../_shared/or/travelCompanion.ts";
import type { AskRow } from "./execAgentAsk.ts";
import { joinNames, plain, repliesOn, sameMatter, verdictOf } from "./familyQuestion.ts";
import { openNotes } from "./homeMatter.ts";

const DAY = 86_400_000;

// ── what is asked ────────────────────────────────────────────────────────────────────────────────────────────────────
/** [day] = days from today; null = where things stand. */
export interface PlanAsk { day: number | null; money: boolean }
const WHAT = "(?:ايه|ايش|وش|شنو|شو)";
const PLAN = new RegExp(`(?:^| )(?:${WHAT} (?:هي )?(?:ال)?(?:خطه|خطتنا)|(?:ال)?(?:خطه|خطتنا) .{0,20}${WHAT}|(?:خطه|خطتنا) (?:بكره|بكرا|النهارده|اليوم))`);
/** «عندنا إيه» alone is what there is to eat: it needs its day. */
const AHEAD = new RegExp(`(?:^| )(?:(?:ورانا|عندنا) ${WHAT}|${WHAT} (?:اللي )?(?:ورانا|عندنا))`);
const STANDS = new RegExp(`(?:^| )و?(?:${WHAT} (?:اللي )?(?:لسه )?(?:فاضل|باقي)|(?:فاضل|باقي|فاضلنا|فاضلي) ${WHAT}|وصلنا (?:لفين|فين|لايه)|(?:وين|فين) وصلنا|الخطه وصلت|${WHAT} (?:اللي )?(?:خلص|اتعمل)|خلصنا كل (?:شي|حاجه))`);
const A_DAY = /(?:^| )ل?(?:بكره|بكرا|باجر|النهارده|اليوم)(?= |$)/;
/** Every word must be one of these: «فاضل إيه من المرتب» and «عندنا إيه ناكله» ask about something else. */
const PLAN_WORD = new RegExp(
  `^[وف]?(?:${WHAT}|هي|هو|اللي|لسه|خلص|خلصت|خلصنا|اتعمل|فاضل|فاضلنا|فاضلي|باقي|بقي|(?:ال)?خطه|خطتنا|(?:ال)?جديده|بتاعه|بتاعت|من|في|ل|ل?(?:بكره|بكرا|باجر|النهارده|اليوم)|لليوم|للنهارده|بعد|دلوقتي|الحين|الحينه|` +
    `ورانا|عندنا|علينا|عليا|عليه|نعمله|يتعمل|وصلنا|وصلت|لفين|فين|لايه|وين|مين|منو|كام|كم|(?:ال)?فلوس|(?:ال)?بيزات|كاش|معايا|معاي|معانا|معنا|طب|طيب|زين|تمام|زاد|يا|قولي|قوليلي|طمني|طمنيني|كده|كل|شي|حاجه|تاني|` +
    `قبل|(?:ال)?(?:ساعه|صبح|ضهر|ظهر|عصر|مغرب|عشا)|ونص|(?:ال)?\\d+|جنيه|ريال|درهم|دينار)$`,
);
export function planQuestion(said: string): PlanAsk | null {
  const p = plain(said);
  if (p.length > 90 || !p.split(" ").every((w) => PLAN_WORD.test(w))) return null;
  const plan = PLAN.test(p) || (AHEAD.test(p) && (A_DAY.test(p) || /ورانا/.test(p)));
  if (!plan && !STANDS.test(p)) return null;
  const day = /بعد (?:بكره|بكرا)/.test(p) ? 2 : /بكره|بكرا|باجر|غدا/.test(p) ? 1 : /النهارده|اليوم/.test(p) ? 0 : null;
  return { day: plan ? day ?? 0 : day, money: /(?:^| )و?(?:كام|كم|(?:ال)?فلوس|(?:ال)?بيزات|معايا|معاي|معانا|معنا)(?= |$)/.test(p) };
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
    else if (/declined|unavailable/.test(e.status)) { if (!mine) out.left.push(`${what}: ${name(e.to_user_id)} اعتذر، ومحتاج حد تاني`); }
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
const TOUCHES = new RegExp(
  "خطه|بكره|بكرا|باجر|النهارده|اليوم|فاضل|باقي|بقي|نعمل|اعمل|نتصرف|هيوصل|مش هقدر|ميزاني|خلصنا|طمن(?:ي|ون|وا)|(?:وش|شو|شنو|ايه اللي) (?:صار|حصل)|" +
    "[هب]?[نا]?لحق|[هب]?[يت]?كفي|(?:مين|منو) (?:اللي )?[هبي]|يقصر|(?:فلوس|بيزات|مبلغ|كاش)(?= |$)",
);
export const touchesPlan = (said: string): boolean => TOUCHES.test(plain(said));
export function planBlock(plan: OpenPlan): string {
  const lines = [...plan.now, ...plan.set.map((l) => `مترتب: ${l}`), ...plan.left.map((l) => `فاضل: ${l}`), ...plan.done.map((l) => `خلص: ${l}`)].slice(0, 12);
  return lines.length < 2 ? "" : "\n=== الخطة المفتوحة (حقايق من السجلات) ===\n" + lines.map((l) => `- ${l}\n`).join("") +
    "لو رسالته عن الخطة: اقترح للّي فاضل بس، وماتعيدش اللي خلص، وماتقولش على حاجة «خلصت» وهي مش مكتوبة خلص. الدوا والدكتور مايتأجلوش. حد اعتذر: دوّر على بديل من غير لوم ومن غير ما تقول السبب.\n=== نهاية الخطة ===\n";
}

// ── «لسه ماجبتش دوا ماما»، «جبت دوا ماما» ────────────────────────────────────────────────────────────────────────────
export interface BuyStep { tool: "add_shopping_item" | "complete_shopping_item"; input: Record<string, unknown>; line: string }
const BOUGHT = "(?:جبت|جبنا|اشتريت|اشترينا)";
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
  return steps.slice(0, 5);
}
export const mayBuy = (said: string): boolean => /(?:جبت|جبنا|اشتريت|اشترينا)/.test(said);
