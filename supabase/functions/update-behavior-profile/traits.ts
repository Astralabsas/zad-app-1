// traits.ts — E33-2: سمات تانية في zad_household_twin من داتا متخزنة أصلاً. بقواعد مش بموديل. كل سمة ليها دليل
// (evidence_count) ونافذة (window_days) وثقة، ومعاها last_seen/cycle_days للذبول وقت القراية (zad_twin_weight).
// دليل أقل من الحد = مفيش سمة، ولو السلوك اتغيّر السمة بتضعف أو مابتتكتبش.
//   consumption   : معدل استهلاك الأساسيات (من قرايات المخزن، نفس قاعدة zad_recompute_consumption).
//   weekly_rhythm : يوم الأسبوع اللي شرا البيت بيتكرر فيه.
//   season_rhythm : موسم صرف البقالة فيه أعلى، متكرر في سنتين على الأقل (سنة واحدة مش دليل على موسم).
//   commitment    : دفعة شهرية متكررة لنفس الجهة بنفس المبلغ تقريباً.
//   transport     : بنزين / عربية أجرة / مواصلات عامة. بيوصف اللي اتدفع بس: مابيفترضش إن عنده عربية.
//   spend_pattern : E33 7.11 بصمة الصرف: محل البقالة المعتاد، ومبالغ صغيرة بتتكرر، ويوم الصرف بيعلى فيه.
//   context_rhythm: E33 7.8 الصرف في الويك إند قصاد باقي الأسبوع، وفي الأيام الممطرة قصاد الجافة، من ختم السياق على
//                   zad_events.context. الطقس مابيتخمنش: يوم من غير طقس مسجّل مش من الجنبين.
// الكلمات تحت بيانات مطابقة مع المعاملات: ممنوع تترجم. مفيش أي استنتاج صحي: الصحة برّه الالتزامات خالص.

import { PURCHASE_SOURCES, restockKey } from "../_shared/restockCycle.ts";
import { GROCERY, localDate } from "./habits.ts";
import type { StapleTrait } from "./staples.ts";

const DAY_MS = 86_400_000;

export type BehaviourKind = "consumption" | "weekly_rhythm" | "season_rhythm" | "commitment" | "transport" | "spend_pattern" | "context_rhythm";

export const CONSUMPTION_WINDOW_DAYS = 120;
export const WEEKLY_WINDOW_DAYS = 90;
export const TRANSPORT_WINDOW_DAYS = 90;
export const COMMITMENT_WINDOW_DAYS = 200;
export const SEASON_WINDOW_DAYS = 1100;

export interface TraitRow {
  trait: BehaviourKind;
  key: string;
  value: Record<string, string | number | null> & { last_seen: string; cycle_days: number };
  evidence_count: number;
  window_days: number;
  confidence: number;
}

export interface TwinTxn {
  id?: string | null;
  created_at: string | null;
  amount: number | string | null;
  category: string | null;
  merchant_name: string | null;
  title: string | null;
  is_expense: boolean | null;
  txn_kind?: string | null;
}

export interface Reading {
  user_id: string | null;
  item_name: string | null;
  qty: number | string | null;
  observed_at: string | null;
  source: string | null;
}

const median = (xs: readonly number[]) => {
  const s = [...xs].sort((a, b) => a - b);
  const m = Math.floor(s.length / 2);
  return s.length % 2 ? s[m] : (s[m - 1] + s[m]) / 2;
};
const near = (xs: readonly number[], mid: number, tolerance: number) =>
  xs.filter((x) => Math.abs(x - mid) <= mid * tolerance).length / xs.length;
const round2 = (x: number) => Math.round(x * 100) / 100;
const daysBetween = (a: string, b: string) => (Date.parse(b) - Date.parse(a)) / DAY_MS;

/** المصروف الفعلي (من غير التحويلات) جوه النافذة، بتاريخه المحلي. */
function spends(txns: readonly TwinTxn[], tz: string, windowDays: number, now: number) {
  const out: Array<{ t: TwinTxn; date: string; amount: number }> = [];
  for (const t of txns) {
    const amount = Number(t.amount);
    const at = Date.parse(String(t.created_at ?? ""));
    if (!t.is_expense || t.txn_kind === "transfer" || !(amount > 0) || !Number.isFinite(at)) continue;
    if (at > now || now - at > windowDays * DAY_MS) continue;
    out.push({ t, date: localDate(at, tz), amount });
  }
  return out;
}

const isGrocery = (t: TwinTxn) => GROCERY.test(`${t.category ?? ""} ${t.merchant_name ?? ""}`);

// ── الاستهلاك ───────────────────────────────────────────────────────────────────────────────────────────

export function consumptionTraits(
  readings: readonly Reading[],
  staples: readonly StapleTrait[],
  pantry: ReadonlyArray<{ item_name: string | null; unit?: string | null }>,
  tz: string,
  now = Date.now(),
): TraitRow[] {
  const by = new Map<string, Map<string, Array<{ qty: number; at: number; source: string }>>>();
  for (const r of readings) {
    const key = restockKey(String(r.item_name ?? ""));
    const at = Date.parse(String(r.observed_at ?? ""));
    const qty = Number(r.qty);
    if (!key || r.qty === null || !Number.isFinite(qty) || !Number.isFinite(at)) continue;
    if (at > now || now - at > CONSUMPTION_WINDOW_DAYS * DAY_MS) continue;
    const users = by.get(key) ?? by.set(key, new Map()).get(key)!;
    const user = String(r.user_id ?? "");
    (users.get(user) ?? users.set(user, []).get(user)!).push({ qty, at, source: String(r.source ?? "") });
  }
  const out: TraitRow[] = [];
  for (const staple of staples) {
    const drops: Array<{ rate: number; at: number }> = [];
    const buys: Array<{ rate: number; at: number }> = [];
    for (const rows of by.get(staple.key)?.values() ?? []) {
      rows.sort((a, b) => a.at - b.at);
      for (let i = 1; i < rows.length; i++) {
        const [prev, cur] = [rows[i - 1], rows[i]];
        const days = (cur.at - prev.at) / DAY_MS;
        if (cur.qty < prev.qty && days >= 0.5 && days <= 30) drops.push({ rate: (prev.qty - cur.qty) / days, at: cur.at });
        // الشرا المتكرر: اللي اتشرا ÷ الأيام. «chat_add/إيد» ممكن تكون تصحيح عدّ.
        else if (cur.qty > prev.qty && days >= 1 && days <= 60 && cur.source !== "chat_add" && (PURCHASE_SOURCES as readonly string[]).includes(cur.source)) {
          buys.push({ rate: (cur.qty - prev.qty) / days, at: cur.at });
        }
      }
    }
    const [samples, from] = drops.length >= 3 ? [drops, "use"] : [buys, "repurchase"];
    if (samples.length < 3) continue;
    const rates = samples.map((s) => s.rate);
    const mid = median(rates);
    const agree = near(rates, mid, 0.5);
    const perWeek = round2(mid * 7);
    if (agree < 2 / 3 || !(perWeek > 0)) continue;
    const unit = pantry.find((p) => restockKey(String(p.item_name ?? "")) === staple.key)?.unit?.trim() || null;
    out.push({
      trait: "consumption",
      key: staple.key,
      value: {
        item: staple.value.item,
        per_week: perWeek,
        unit,
        from,
        last_seen: localDate(Math.max(...samples.map((s) => s.at)), tz),
        cycle_days: Math.max(7, staple.value.cycle_days),
      },
      evidence_count: samples.length,
      window_days: CONSUMPTION_WINDOW_DAYS,
      // الشرا المتكرر تقدير أضعف من النزول الفعلي.
      confidence: round2(agree * Math.min(1, samples.length / 6) * (from === "use" ? 1 : 0.8)),
    });
  }
  return out;
}

// ── الإيقاع الأسبوعي ────────────────────────────────────────────────────────────────────────────────────

export const WEEKLY_MIN_DAYS = 8;

/** أيام الشرا = قرايات الشرا في المخزن + معاملات البقالة، كل يوم مرة. */
export function weeklyRhythmTraits(
  purchases: ReadonlyArray<{ observed_at: string | null }>,
  txns: readonly TwinTxn[],
  tz: string,
  now = Date.now(),
): TraitRow[] {
  const days = new Set<string>();
  for (const p of purchases) {
    const at = Date.parse(String(p.observed_at ?? ""));
    if (Number.isFinite(at) && at <= now && now - at <= WEEKLY_WINDOW_DAYS * DAY_MS) days.add(localDate(at, tz));
  }
  for (const s of spends(txns, tz, WEEKLY_WINDOW_DAYS, now)) if (isGrocery(s.t)) days.add(s.date);
  const sorted = [...days].sort();
  if (sorted.length < WEEKLY_MIN_DAYS || daysBetween(sorted[0], sorted[sorted.length - 1]) < 28) return [];
  const out: TraitRow[] = [];
  for (let weekday = 0; weekday < 7; weekday++) {
    const on = sorted.filter((d) => new Date(`${d}T00:00:00Z`).getUTCDay() === weekday);
    const share = on.length / sorted.length;
    if (on.length < 4 || share < 0.35) continue;
    out.push({
      trait: "weekly_rhythm",
      key: `d${weekday}`,
      value: { weekday, days_total: sorted.length, last_seen: on[on.length - 1], cycle_days: 14 },
      evidence_count: on.length,
      window_days: WEEKLY_WINDOW_DAYS,
      confidence: round2(Math.min(1, share / 0.6) * Math.min(1, sorted.length / 12)),
    });
  }
  return out;
}

// ── الإيقاع الموسمي ─────────────────────────────────────────────────────────────────────────────────────

export const SEASON_EXTRA = 1.25;
/** قرار المالك (7.8): مفيش نمط قبل ٣ مشاهدات (٣ مواسم عالية). */
export const SEASON_MIN_OBSERVATIONS = 3;
const SEASONS = ["winter", "spring", "summer", "autumn"] as const;

/**
 * الشهر «كامل» لو فيه صرف بقالة ومش أول شهر اتشاف ولا الشهر الحالي. موسم السنة بيتحسب لما شهوره التلاتة كاملة،
 * وعالي لما متوسطه ≥ SEASON_EXTRA من وسيط كل الشهور. السمة محتاجة ٣ مواسم من نفس النوع على الأقل عاليين،
 * وآخر واحد منهم عالي (غير كده السلوك اتغيّر).
 */
export function seasonTraits(txns: readonly TwinTxn[], tz: string, now = Date.now()): TraitRow[] {
  const months = new Map<number, number>();
  for (const s of spends(txns, tz, SEASON_WINDOW_DAYS, now)) {
    if (!isGrocery(s.t)) continue;
    const m = Number(s.date.slice(0, 4)) * 12 + Number(s.date.slice(5, 7)) - 1;
    months.set(m, (months.get(m) ?? 0) + s.amount);
  }
  const today = localDate(now, tz);
  const current = Number(today.slice(0, 4)) * 12 + Number(today.slice(5, 7)) - 1;
  const first = Math.min(...months.keys());
  months.delete(first);
  months.delete(current);
  if (months.size < 12) return [];
  const base = median([...months.values()]);
  if (!(base > 0)) return [];
  const out: TraitRow[] = [];
  for (let s = 0; s < 4; s++) {
    // الشتا = ديسمبر + يناير + فبراير، وسنته سنة يناير.
    const instances: Array<{ ratio: number; end: number }> = [];
    for (let year = Math.floor(first / 12); year <= Math.floor(current / 12) + 1; year++) {
      const start = year * 12 - 1 + s * 3;
      const parts = [start, start + 1, start + 2].map((m) => months.get(m));
      if (parts.some((v) => v === undefined)) continue;
      instances.push({ ratio: (parts as number[]).reduce((a, b) => a + b, 0) / 3 / base, end: start + 2 });
    }
    const high = instances.filter((i) => i.ratio >= SEASON_EXTRA);
    if (high.length < SEASON_MIN_OBSERVATIONS || high.length / instances.length < 2 / 3 || instances[instances.length - 1].ratio < SEASON_EXTRA) {
      continue;
    }
    const end = instances[instances.length - 1].end;
    out.push({
      trait: "season_rhythm",
      key: SEASONS[s],
      value: {
        season: SEASONS[s],
        extra_pct: Math.round((median(high.map((i) => i.ratio)) - 1) * 100),
        last_seen: new Date(Date.UTC(Math.floor(end / 12), (end % 12) + 1, 0)).toISOString().slice(0, 10),
        cycle_days: 365,
      },
      evidence_count: high.length,
      window_days: SEASON_WINDOW_DAYS,
      confidence: round2((high.length / instances.length) * Math.min(1, high.length / 3)),
    });
  }
  return out;
}

// ── التنقل ──────────────────────────────────────────────────────────────────────────────────────────────

export type TransportMode = "fuel" | "ride" | "transit";

/** كلمة عربي كاملة (بـ«ال» أو من غيرها): \b مابيشتغلش على العربي. */
const word = (words: string) => new RegExp(`(^|[^\\p{L}])(ال|لل|بال)?(${words})($|[^\\p{L}])`, "u");

const FUEL = word("بنزين|بنزينة|بنزينه|وقود|سولار");
const FUEL_EN = /\b(fuel|petrol|benzin|gas station)\b/i;
const RIDE = word("أوبر|اوبر|تاكسي|تكسي|إندرايف|اندرايف|ديدي");
const RIDE_EN = /\b(uber|careem|indrive|indriver|didi|taxi)\b/i;
const NOT_RIDE = /eats|food|quik|pay|ايتس|إيتس/i;
const TRANSIT = word("قطار|أتوبيس|اتوبيس|ميكروباص");
/** «كريم» اسم ودهان، و«مترو» سوبرماركت، و«bolt» مسمار: مابيتحسبوش غير تحت فئة المواصلات. */
const RIDE_IN_TRANSPORT = new RegExp(`${word("كريم").source}|\\bbolt\\b`, "iu");
const TRANSIT_IN_TRANSPORT = new RegExp(`${word("مترو|باص").source}|\\bmetro\\b`, "iu");
// التركي بيتقارن بعد toLocaleLowerCase("tr") عشان İ وI، وحدود الكلمة بـ\p{L} عشان ç وş وü.
const FUEL_TR = word("akaryakıt|benzin|motorin|mazot");
const RIDE_TR = word("taksi|bitaksi");
const TRANSIT_TR = word("otobüs|metrobüs|dolmuş|tren|vapur|istanbulkart");
const lowerTr = (s: string) => s.toLocaleLowerCase("tr");

export function transportMode(t: Pick<TwinTxn, "category" | "merchant_name" | "title">): TransportMode | null {
  const category = String(t.category ?? "");
  const text = `${t.merchant_name ?? ""} ${t.title ?? ""}`;
  const tr = lowerTr(text);
  if (/بقال|مطاعم|مطعم|صح|grocery|restaurant|market|restoran|sağlık/i.test(category)) return null;
  const transport = /مواصلات|نقل|transport|ulaşım/i.test(lowerTr(category));
  if (/وقود/.test(category) || FUEL.test(text) || FUEL_EN.test(text) || FUEL_TR.test(tr)) return "fuel";
  if (!NOT_RIDE.test(text) && (RIDE.test(text) || RIDE_EN.test(text) || RIDE_TR.test(tr) || (transport && RIDE_IN_TRANSPORT.test(text)))) return "ride";
  if (TRANSIT.test(text) || TRANSIT_TR.test(tr) || (transport && TRANSIT_IN_TRANSPORT.test(text))) return "transit";
  return null;
}

export const TRANSPORT_MIN_DAYS = 4;

export function transportTraits(txns: readonly TwinTxn[], tz: string, now = Date.now()): TraitRow[] {
  const by = new Map<TransportMode, Set<string>>();
  for (const s of spends(txns, tz, TRANSPORT_WINDOW_DAYS, now)) {
    const mode = transportMode(s.t);
    if (mode) (by.get(mode) ?? by.set(mode, new Set()).get(mode)!).add(s.date);
  }
  const today = localDate(now, tz);
  const out: TraitRow[] = [];
  for (const [mode, set] of by) {
    const days = [...set].sort();
    if (days.length < TRANSPORT_MIN_DAYS || daysBetween(days[0], days[days.length - 1]) < 21) continue;
    const span = Math.max(30, daysBetween(days[0], today));
    const perMonth = days.length / span * 30;
    // آخر ٣٠ يوم قصاد المعتاد: لو قلّ أو وقف الثقة بتقل.
    const recent = Math.min(1, days.filter((d) => daysBetween(d, today) < 30).length / Math.max(1, Math.floor(perMonth)));
    if (recent === 0) continue;
    const gaps = days.slice(1).map((d, i) => daysBetween(days[i], d));
    out.push({
      trait: "transport",
      key: mode,
      value: {
        mode,
        per_month: Math.max(1, Math.round(perMonth)),
        last_seen: days[days.length - 1],
        cycle_days: Math.max(14, Math.round(median(gaps))),
      },
      evidence_count: days.length,
      window_days: TRANSPORT_WINDOW_DAYS,
      confidence: round2(Math.min(1, days.length / 8) * recent),
    });
  }
  return out;
}

// ── الالتزامات المتكررة ─────────────────────────────────────────────────────────────────────────────────

const HEALTH = /صيدل|دوا|دواء|أدوية|ادوية|علاج|صحة|صحه|صحي|طبي|طبيب|دكتور|عياد|مستشفى|مستشفي|معمل|تحاليل|أشعة|اشعة|pharmac|clinic|hospital|medical|health|doctor|dr\.|\blab\b|nahdi|النهدي/i;
const HEALTH_TR = /eczane|ilaç|hastane|klinik|doktor|sağlık|laboratuvar|tahlil|diş hek/;
/** صرف صحي بأي لغة: مابيتستنتجش منه أي سمة. */
function isHealth(t: Pick<TwinTxn, "category" | "merchant_name" | "title">): boolean {
  const what = `${t.category ?? ""} ${t.merchant_name ?? ""} ${t.title ?? ""}`;
  return HEALTH.test(what) || HEALTH_TR.test(lowerTr(what));
}

const NOT_A_PAYEE = /^(com|org|net)\.|^\*+\d*$|^\d+$/i;

export function commitmentTraits(txns: readonly TwinTxn[], tz: string, now = Date.now()): TraitRow[] {
  const by = new Map<string, { name: string; days: Map<string, number> }>();
  for (const s of spends(txns, tz, COMMITMENT_WINDOW_DAYS, now)) {
    const name = String(s.t.merchant_name || s.t.title || "").replace(/\s+/g, " ").trim().slice(0, 60);
    const key = restockKey(name);
    if (!key || name.length < 2 || NOT_A_PAYEE.test(name)) continue;
    if (isHealth(s.t)) continue;
    // شرا البيت والمطاعم والمواصلات عادة صرف مش التزام.
    if (isGrocery(s.t) || /مطاعم|مطعم/.test(s.t.category ?? "") || transportMode(s.t)) continue;
    const e = by.get(key) ?? { name, days: new Map<string, number>() };
    e.days.set(s.date, (e.days.get(s.date) ?? 0) + s.amount);
    by.set(key, e);
  }
  const today = localDate(now, tz);
  const out: TraitRow[] = [];
  for (const [key, e] of by) {
    const days = [...e.days.keys()].sort();
    if (days.length < 3 || daysBetween(days[days.length - 1], today) > 45) continue;
    const gaps = days.slice(1).map((d, i) => daysBetween(days[i], d));
    const monthly = gaps.filter((g) => g >= 26 && g <= 35).length / gaps.length;
    const amounts = days.map((d) => e.days.get(d)!);
    const amount = median(amounts);
    const steady = near(amounts, amount, 0.15);
    if (monthly < 2 / 3 || steady < 2 / 3) continue;
    out.push({
      trait: "commitment",
      key,
      value: { name: e.name, amount: round2(amount), last_seen: days[days.length - 1], cycle_days: 35 },
      evidence_count: days.length,
      window_days: COMMITMENT_WINDOW_DAYS,
      confidence: round2(Math.min(monthly, steady) * Math.min(1, (days.length - 1) / 4)),
    });
  }
  return out.sort((a, b) => b.confidence - a.confidence).slice(0, 15);
}

// ── بصمة الصرف ونقط الضعف (E33 7.11) ────────────────────────────────────────────────────────────────

export const SPEND_WINDOW_DAYS = 90;
export const STORE_MIN_DAYS = 6;
export const SMALL_MIN_DAYS = 8;
export const WEEKDAY_MIN_DAYS = 4;

/** من معاملات البيت بس. الصحة والتحويلات برّه، والمبالغ الكبيرة (إيجار وقسط) مش من أيام الصرف. */
export function spendPatternTraits(txns: readonly TwinTxn[], tz: string, now = Date.now()): TraitRow[] {
  const all = spends(txns, tz, SPEND_WINDOW_DAYS, now)
    .filter((s) => !isHealth(s.t));
  if (all.length < SMALL_MIN_DAYS) return [];
  const usual = median(all.map((s) => s.amount));
  const out: TraitRow[] = [];
  const row = (key: string, value: Record<string, string | number>, lastSeen: string, evidence: number, confidence: number) =>
    out.push({
      trait: "spend_pattern",
      key,
      value: { ...value, last_seen: lastSeen, cycle_days: 30 },
      evidence_count: evidence,
      window_days: SPEND_WINDOW_DAYS,
      confidence: round2(Math.min(1, confidence)),
    });

  const merchants = new Map<string, { name: string; grocery: boolean; days: Set<string>; amounts: number[] }>();
  for (const s of all) {
    const name = String(s.t.merchant_name ?? "").replace(/\s+/g, " ").trim().slice(0, 60);
    const key = restockKey(name);
    if (!key || name.length < 2 || NOT_A_PAYEE.test(name)) continue;
    const e = merchants.get(key) ?? { name, grocery: isGrocery(s.t), days: new Set<string>(), amounts: [] };
    e.days.add(s.date);
    e.amounts.push(s.amount);
    merchants.set(key, e);
  }
  const groceryDays = new Set(all.filter((s) => isGrocery(s.t)).map((s) => s.date));
  const small: Array<[string, { name: string; days: Set<string>; amounts: number[] }]> = [];
  for (const [key, e] of merchants) {
    const lastSeen = [...e.days].sort().at(-1)!;
    if (e.grocery) {
      const share = e.days.size / groceryDays.size;
      if (e.days.size >= STORE_MIN_DAYS && share > 0.5) {
        row(`store:${key}`, { type: "store", name: e.name, share_pct: Math.round(share * 100) }, lastSeen, e.days.size, share);
      }
    } else if (e.days.size >= SMALL_MIN_DAYS && median(e.amounts) <= usual) {
      small.push([key, e]);
    }
  }
  for (const [key, e] of small.sort((a, b) => b[1].days.size - a[1].days.size).slice(0, 3)) {
    const perMonth = e.amounts.reduce((a, b) => a + b, 0) / SPEND_WINDOW_DAYS * 30;
    row(`small:${key}`, { type: "small", name: e.name, per_month: round2(perMonth) },
      [...e.days].sort().at(-1)!, e.days.size, e.days.size / 12);
  }

  const everyday = all.filter((s) => s.amount <= usual * 20);
  const total = everyday.reduce((a, s) => a + s.amount, 0);
  for (let weekday = 0; weekday < 7 && total > 0; weekday++) {
    const on = everyday.filter((s) => new Date(`${s.date}T00:00:00Z`).getUTCDay() === weekday);
    const days = [...new Set(on.map((s) => s.date))].sort();
    const share = on.reduce((a, s) => a + s.amount, 0) / total;
    if (days.length < WEEKDAY_MIN_DAYS || share < 0.3) continue;
    row(`day:${weekday}`, { type: "weekday", weekday, share_pct: Math.round(share * 100) }, days.at(-1)!, days.length,
      (share / 0.4) * (days.length / 8));
  }
  return out;
}

// ── إيقاع الصرف بالسياق (E33 7.8) ──────────────────────────────────────────────────────────────────

export const CONTEXT_WINDOW_DAYS = 90;
export const CONTEXT_MIN_DAYS = 8;
export const CONTEXT_MIN_GAP = 0.3;
/** مطر الطقس المسجّل: نفس حد «جو ينفع للخروج» (familyTime.outdoorDay). */
export const RAINY_MM = 1;

/** ختم zad_events.context لحدث: اللي محتاجينه بس. */
export interface EventContext {
  weekend?: boolean | null;
  travelling?: boolean | null;
  weather?: { rain_mm?: number | null } | null;
}

/**
 * متوسط الصرف اليومي (على أيام فيها صرف) في جنبين من نفس السياق. اليوم بيتحسب بس لو كل مصروفه الفعلي ليه ختم سياق
 * (من غير ما نخمّن)، ومش في سفر. الصحة والتحويلات والمبالغ الكبيرة برّه (نفس قواعد بصمة الصرف). حساب القاصر
 * بيتفضّى في zad_twin_write_traits. فرق أقل من ٣٠٪ أو أيام أقل من ٨ في جنب = مفيش سمة.
 */
export function contextRhythmTraits(
  txns: readonly TwinTxn[],
  contexts: ReadonlyMap<string, EventContext>,
  tz: string,
  now = Date.now(),
): TraitRow[] {
  const all = spends(txns, tz, CONTEXT_WINDOW_DAYS, now)
    .filter((s) => !isHealth(s.t));
  if (all.length < CONTEXT_MIN_DAYS * 2) return [];
  const usual = median(all.map((s) => s.amount));
  const days = new Map<string, { sum: number; complete: boolean; ctx: EventContext | null }>();
  for (const s of all) {
    if (s.amount > usual * 20) continue;
    const day = days.get(s.date) ?? { sum: 0, complete: true, ctx: null };
    const ctx = s.t.id ? contexts.get(String(s.t.id)) : undefined;
    if (!ctx) day.complete = false;
    else day.ctx ??= ctx;
    day.sum += s.amount;
    days.set(s.date, day);
  }
  const usable = [...days].filter(([, d]) => d.complete && d.ctx && d.ctx.travelling !== true);
  const out: TraitRow[] = [];
  const pair = (key: string, a: string, b: string, sideOf: (c: EventContext) => string | null) => {
    const sides: Record<string, { sum: number; dates: string[] }> = { [a]: { sum: 0, dates: [] }, [b]: { sum: 0, dates: [] } };
    for (const [date, d] of usable) {
      const side = sideOf(d.ctx!);
      if (side === null) continue;
      sides[side].sum += d.sum;
      sides[side].dates.push(date);
    }
    const [na, nb] = [sides[a].dates.length, sides[b].dates.length];
    if (na < CONTEXT_MIN_DAYS || nb < CONTEXT_MIN_DAYS) return;
    const [avgA, avgB] = [sides[a].sum / na, sides[b].sum / nb];
    const [hi, lo] = avgA >= avgB ? [a, b] : [b, a];
    const [avgHi, avgLo] = hi === a ? [avgA, avgB] : [avgB, avgA];
    const gap = (avgHi - avgLo) / avgLo;
    if (!(avgLo > 0) || gap < CONTEXT_MIN_GAP) return;
    const dates = [...sides[a].dates, ...sides[b].dates].sort();
    out.push({
      trait: "context_rhythm",
      key,
      value: {
        pair: key,
        higher: hi,
        lower: lo,
        gap_pct: Math.round(gap * 100),
        avg_higher: round2(avgHi),
        avg_lower: round2(avgLo),
        days_higher: sides[hi].dates.length,
        days_lower: sides[lo].dates.length,
        last_seen: dates[dates.length - 1],
        cycle_days: 30,
      },
      evidence_count: na + nb,
      window_days: CONTEXT_WINDOW_DAYS,
      confidence: round2(Math.min(1, Math.min(na, nb) / 16) * Math.min(1, gap / 0.6)),
    });
  };
  pair("weekend", "weekend", "weekday", (c) => (typeof c.weekend === "boolean" ? (c.weekend ? "weekend" : "weekday") : null));
  pair("rain", "rainy", "dry", (c) => {
    const mm = c.weather?.rain_mm;
    return typeof mm === "number" && Number.isFinite(mm) ? (mm >= RAINY_MM ? "rainy" : "dry") : null;
  });
  return out;
}

// ── التجميع ─────────────────────────────────────────────────────────────────────────────────────────────

export interface TraitSources {
  /** null = القراية فشلت. */
  txns: readonly TwinTxn[] | null;
  purchases: ReadonlyArray<{ item_name: string | null; observed_at: string | null }> | null;
  readings: readonly Reading[] | null;
  pantry: ReadonlyArray<{ item_name: string | null; unit?: string | null }> | null;
  staples: readonly StapleTrait[] | null;
  /** معاملة → ختم سياق حدثها. undefined/null = القراية فشلت أو مش مطلوبة (النوع مابيتلمسش). */
  contexts?: ReadonlyMap<string, EventContext> | null;
}

/**
 * الأنواع اللي مصادرها اتقرت وصفوفها. نوع مش في `kinds` مابيتلمسش في الداتابيز: قراية فشلت مش معناها «مفيش دليل».
 */
export function behaviourTraits(s: TraitSources, tz: string, now = Date.now()): { kinds: BehaviourKind[]; rows: TraitRow[] } {
  const kinds: BehaviourKind[] = [];
  const rows: TraitRow[] = [];
  const add = (kind: BehaviourKind, found: TraitRow[]) => {
    kinds.push(kind);
    rows.push(...found);
  };
  if (s.readings && s.pantry && s.staples) add("consumption", consumptionTraits(s.readings, s.staples, s.pantry, tz, now));
  if (s.txns) {
    if (s.purchases) add("weekly_rhythm", weeklyRhythmTraits(s.purchases, s.txns, tz, now));
    add("season_rhythm", seasonTraits(s.txns, tz, now));
    add("commitment", commitmentTraits(s.txns, tz, now));
    add("transport", transportTraits(s.txns, tz, now));
    add("spend_pattern", spendPatternTraits(s.txns, tz, now));
    if (s.contexts) add("context_rhythm", contextRhythmTraits(s.txns, s.contexts, tz, now));
  }
  return { kinds, rows };
}
