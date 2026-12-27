// dailyCards.ts — كروت الصبح من القواعد، من غير موديل (قرار المالك ٢٠٢٦-١٢-٢٤).
//
// التحليل اليومي كان بيسأل الموديل بحوالي ٢٧ ألف توكن لكل حساب عشان يقول حاجات اللقطة وملاحظات الفريق
// عارفاها أصلاً، وبمفتاح مخترع كل مرة (نفس الدوا تحت تسع مفاتيح). هنا: نفس الحقيقة = نفس المفتاح.

import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { dayName, daysText, moneyIn } from "../_shared/arabicText.ts";
import { nextRenewal } from "../_shared/nextRenewal.ts";
import { medicineCards, type MedicineRow, type StaffCard, staffCard, type StaffNote } from "./staff.ts";
import { addDays } from "./systemAnswers.ts";

export interface DailyCard {
  tool: "emit_insight" | "ask_user";
  input: Record<string, unknown> & { dedupe_key: string; title: string; body: string };
}

/** التزام بموعد واحد (due_date من غير due_day) — فحص الأيجنت اليومي مابيشوفوش. */
export interface DueBill {
  title: string;
  amount: number | null;
  due_date: string;
}

/** اشتراك نشط قرب ميعاد تجديده — عشان اللي مش مربوط بتليجرام ياخد تذكير من السيرفر برضه. */
export interface DueSubscription {
  title: string;
  amount: number | null;
  renewal_date: string;
}

export interface CardFacts {
  medicines?: MedicineRow[];
  bills?: DueBill[];
  subscriptions?: DueSubscription[];
}

export interface PastCard {
  dedupe_key: string | null;
  body: string | null;
  updated_at: string | null;
  status?: string | null;
  expires_at?: string | null;
}

export const DAILY_CARDS_MAX = 3;
export const REPEAT_QUIET_DAYS = 7;
/** expires_at لكارت سببه راح — مميز عن كارت خلص يومه، عشان لو السبب رجع يتقال على طول. */
const SOLVED = new Date(0).toISOString();
/** ملاحظات من المرسل ده فلوس — مش لحساب طفل. */
const MONEY_SENDERS = new Set(["finance"]);

const emit = (card: StaffCard, extra: Record<string, unknown>): DailyCard => ({
  tool: "emit_insight",
  input: { dedupe_key: card.key, title: card.title, body: card.body, ...extra },
});

const ask = (card: StaffCard, answer_type: "number" | "yes_no"): DailyCard => ({
  tool: "ask_user",
  input: { dedupe_key: card.key, title: card.title, body: card.body, answer_type },
});

// deno-lint-ignore no-explicit-any
function moneyCard(snap: any, extra: Record<string, unknown>): DailyCard | null {
  const available = Number(snap?.available);
  if (snap?.available === null || snap?.available === undefined || !Number.isFinite(available)) return null;
  const money = moneyIn(snap?.currency);
  const rescue = snap?.rescue;
  // الدورة جوه المفتاح: رفض كارت الشهر ده مايسكّتش الشهر الجاي.
  const cycle = String(snap?.cycle?.cycle_start ?? "");
  const critical = available <= 0 ? { priority: "critical" } : {};
  if (rescue?.uncovered?.length) {
    const names = rescue.uncovered.map((o: { name: string }) => o.name);
    const due = rescue.uncovered.map((o: { due?: string | null }) => o.due).filter(Boolean).sort()[0];
    const first = rescue.payNow?.[0]
      ? `نبدأ بدفع «${rescue.payNow[0].name}»؟`
      : rescue.defer?.[0]
      ? `نأجل «${rescue.defer[0].name}»؟`
      : "نكلم صاحب الفلوس نأجل، ولا فيه دخل جاي؟";
    return emit(
      staffCard(
        "money_short",
        `${[...names].sort().join("|")}|${cycle}`,
        "الفلوس مش مكفية الالتزامات",
        `ناقص ${money(rescue.shortfall)} عشان تغطي ${names.slice(0, 2).join("، ")}` +
          `${names.length > 2 ? " وغيرهم" : ""}${due ? ` قبل ${dayName(due)}` : ""}. ${first}`,
      ),
      { kind: "alert", ...critical, ...extra },
    );
  }
  if (available >= 0) return null;
  const left = Number(snap?.cycle?.days_left);
  return emit(
    staffCard(
      "money_negative",
      cycle,
      "المتاح بقى تحت الصفر",
      `المتاح ناقص ${money(-available)}${left > 0 ? ` وفاضل ${daysText(left)} على آخر الدورة` : ""}. ` +
        "نراجع أكبر المصاريف مع بعض؟",
    ),
    { kind: "alert", ...critical, ...extra },
  );
}

/** سؤال واحد جاهز من اللقطة: التزام، وبعدين يوم المرتب، وبعدين الكاش. */
// deno-lint-ignore no-explicit-any
function readyQuestion(snap: any, dismissed: ReadonlySet<string>): DailyCard | null {
  const money = moneyIn(snap?.currency);
  const ob = snap?.obligation_detection;
  if (ob?.needs_ask && ob.title && ob.amount && ob.dedupe_key && !dismissed.has(ob.dedupe_key)) {
    return ask({
      key: ob.dedupe_key,
      title: "ده التزام ثابت؟",
      body: `بشوف «${ob.title}» بيتكرر بحوالي ${money(ob.amount)}` +
        `${ob.due_day ? ` يوم ${ob.due_day} في الشهر` : ""}. ده التزام ثابت أحسبه كل شهر؟`,
    }, "yes_no");
  }
  const cycle = snap?.cycle_detection;
  if (cycle?.needs_ask && cycle.suggested_day && cycle.dedupe_key && !dismissed.has(cycle.dedupe_key)) {
    return ask({
      key: cycle.dedupe_key,
      title: "المرتب بينزل يوم كام؟",
      body: `باين إن المرتب بينزل يوم ${cycle.suggested_day} في الشهر. أحسب الشهر من اليوم ده؟`,
    }, "yes_no");
  }
  const cash = snap?.cash_reconciliation;
  if (
    cash?.needs_ask && cash.key && Number(cash.cash_on_hand) > 0 && (cash.dismissed_count ?? 0) < 2 &&
    !dismissed.has(cash.key)
  ) {
    return ask({
      key: cash.key,
      title: "الكاش اللي معاك كام؟",
      body: `حسب السحب والمصاريف المسجلة معاك كاش حوالي ${money(cash.cash_on_hand)}. الفعلي كام؟`,
    }, "number");
  }
  return null;
}

/** كل الكروت الممكنة بالترتيب، من غير سقف. */
export function cardCandidates(
  // deno-lint-ignore no-explicit-any
  snap: any,
  rankedNotes: readonly StaffNote[],
  isMinor: boolean,
  facts: CardFacts = {},
): DailyCard[] {
  const today = String(snap?.now_local?.date ?? "");
  const liveFor = (days: number) => /^\d{4}-\d{2}-\d{2}$/.test(today) ? { valid_until: addDays(today, days) } : {};
  // الكارت بيعيش لحد ما ييجي دور تكراره، وبعدين يختفي لوحده لو الحقيقة اتغيرت.
  const until = liveFor(REPEAT_QUIET_DAYS - 1);
  const dismissed = new Set<string>(snap?.dismissed_keys ?? []);
  const cards: DailyCard[] = [];

  if (!isMinor) {
    const money = moneyCard(snap, until);
    if (money) cards.push(money);
  }

  // critical بيتقبل بس لو اللقطة نفسها شايفة دوا قليل (validators.ts).
  const lowSeen = (snap?.upcoming ?? []).some((u: { type?: string }) => u.type === "medication_low");
  for (const m of medicineCards(facts.medicines ?? [], today.slice(0, 7))) {
    // «فاضل يومين» مايعيشش أكتر من يومين.
    cards.push(emit(m.card, { kind: "alert", ...(m.out && lowSeen ? { priority: "critical" } : {}), ...(m.out ? until : liveFor(m.daysLeft)) }));
  }

  if (!isMinor) {
    const money = moneyIn(snap?.currency);
    for (const b of facts.bills ?? []) {
      cards.push(emit(
        staffCard(
          "bill_due",
          `${b.title}|${b.due_date}`,
          "ميعاد دفع قرب",
          `«${b.title}» ميعاده يوم ${dayName(b.due_date)}${b.amount ? `: ${money(b.amount)}` : ""}. اتدفع ولا لسه؟`,
        ),
        { kind: "alert", valid_until: b.due_date },
      ));
    }
    for (const s of facts.subscriptions ?? []) {
      cards.push(emit(
        staffCard(
          "sub_due",
          `${s.title}|${s.renewal_date}`,
          "تجديد اشتراك قرب",
          `اشتراك «${s.title}» تجديده يوم ${dayName(s.renewal_date)}${s.amount ? `: ${money(s.amount)}` : ""}. نكمل ولا نلغيه؟`,
        ),
        { kind: "alert", valid_until: s.renewal_date },
      ));
    }
    const question = readyQuestion(snap, dismissed);
    if (question) cards.push(question);
  }

  for (const n of rankedNotes) {
    if (!n.card || (isMinor && MONEY_SENDERS.has(n.sender))) continue;
    cards.push(emit(n.card, { kind: "insight", ...until }));
  }

  return cards.filter((c) => !dismissed.has(c.input.dedupe_key));
}

/** الرقم اللي بعد «ناقص» — مقياس سوء كارت الفلوس. */
const shortBy = (body: string) => Number(/ناقص ([0-9,]+(?:\.[0-9]+)?)/.exec(body)?.[1].replaceAll(",", "") ?? NaN);

/** نفس المفتاح، بس الخبر بقى أسوأ: الفلوس نقصت أكتر، أو الدوا اللي كان قرب يخلص خلص. */
export function gotWorse(key: string, body: string, before: string): boolean {
  if (key.startsWith("money_")) return shortBy(body) > shortBy(before);
  // The saved card may carry the Gulf wording (gulfWording.ts).
  const out = /خلص حسب المت?سجل/;
  if (key.startsWith("medication_low_")) return out.test(body) && !out.test(before);
  return false;
}

/** يشيل المكرر (آخر ٧ أيام) وبعدين يطبق السقف: ٣ كروت بالكتير، منهم سؤال واحد. */
export function pickCards(candidates: readonly DailyCard[], past: readonly PastCard[], now = Date.now()): DailyCard[] {
  const seen = new Map(past.map((p) => [p.dedupe_key, p]));
  const picked: DailyCard[] = [];
  let asked = false;
  for (const c of candidates) {
    // ask_user و emit_insight بيتشاركوا سقف الـ٣ في validators.ts.
    if (picked.length >= DAILY_CARDS_MAX) break;
    const old = seen.get(c.input.dedupe_key);
    const cameBack = Date.parse(old?.expires_at ?? "") === Date.parse(SOLVED);
    const recent = !cameBack && old?.updated_at && now - Date.parse(old.updated_at) < REPEAT_QUIET_DAYS * 86_400_000;
    if (recent && !gotWorse(c.input.dedupe_key, c.input.body, old!.body ?? "")) continue;
    if (c.tool === "ask_user") {
      if (asked) continue;
      asked = true;
    }
    if (picked.some((p) => p.input.dedupe_key === c.input.dedupe_key)) continue;
    picked.push(c);
  }
  return picked;
}

export function dailyCards(
  // deno-lint-ignore no-explicit-any
  snap: any,
  rankedNotes: readonly StaffNote[],
  isMinor: boolean,
  facts: CardFacts = {},
  past: readonly PastCard[] = [],
  now = Date.now(),
): DailyCard[] {
  return pickCards(cardCandidates(snap, rankedNotes, isMinor, facts), past, now);
}

/**
 * كروت مفتوحة سببها راح (الدوا اتجاب، الفلوس كفّت، القسط اتدفع). القواعد دي بتتحسب كل يوم فغيابها معناه اتحلت؛
 * ملاحظات الفريق بتطلع مرة في الأسبوع فغيابها مش دليل. [read] = اللي اتقرا فعلاً النهارده: قراية فشلت ماتقفلش كارت.
 */
export function solvedKeys(
  past: readonly PastCard[],
  candidates: readonly DailyCard[],
  read: { money: boolean; medicines: boolean; bills: boolean; subscriptions?: boolean },
  now = Date.now(),
): string[] {
  const still = new Set(candidates.map((c) => c.input.dedupe_key));
  return past.flatMap((p) => {
    const key = p.dedupe_key ?? "";
    const rule = /^(money_short|money_negative|medication_low|bill_due|sub_due)_[0-9a-f]{12}$/.exec(key)?.[1];
    if (!rule || p.status !== "pending" || still.has(key) || (p.expires_at && Date.parse(p.expires_at) <= now)) return [];
    const known = rule === "medication_low"
      ? read.medicines
      : rule === "bill_due"
      ? read.bills
      : rule === "sub_due"
      ? (read.subscriptions ?? read.bills)
      : read.money;
    return known ? [key] : [];
  });
}

/** يقرا الأدوية والالتزامات ذات الموعد الواحد وكروت آخر أسبوع، يقفل اللي اتحل، ويرجّع كروت النهارده. */
export async function runDailyCards(
  sb: SupabaseClient,
  userId: string,
  // deno-lint-ignore no-explicit-any
  snap: any,
  rankedNotes: readonly StaffNote[],
  isMinor: boolean,
  now = Date.now(),
): Promise<DailyCard[]> {
  const today = String(snap?.now_local?.date ?? new Date(now).toISOString().slice(0, 10));
  const [meds, dated, subs, chats, said] = await Promise.all([
    sb.from("zad_pharmacy_items")
      .select("name,for_person,remaining_quantity,is_recurring,daily_dose_count,units_per_dose")
      .eq("user_id", userId),
    // اللي ليه due_day فحص الأيجنت اليومي (bill_reminder) بيعلنه، فمانكرروش.
    sb.from("zad_obligations").select("title,amount,due_date").eq("user_id", userId).eq("active", true)
      .is("due_day", null).gte("due_date", today).lte("due_date", addDays(today, 2)),
    sb.from("zad_subscriptions").select("title,amount,renewal_date,due_day,billing_cycle")
      .eq("user_id", userId).eq("is_active", true).limit(100),
    // والمربوط بتليجرام البوت بيبعتله كل التزام واشتراك خلال ٣ أيام (runDailySubscriptionAlerts).
    sb.from("telegram_bindings").select("chat_id").eq("user_id", userId).limit(1),
    sb.from("zad_insights").select("dedupe_key,body,updated_at,status,expires_at").eq("user_id", userId)
      .gte("updated_at", new Date(now - (REPEAT_QUIET_DAYS + 1) * 86_400_000).toISOString()),
  ]);
  // من غير معرفة اللي اتقال، السكوت أحسن من التكرار.
  if (said.error) {
    console.error("[daily-cards] insights read failed:", said.error.message);
    return [];
  }
  const onTelegram = ((chats.data ?? []) as Array<{ chat_id: unknown }>).some((b) => b.chat_id != null);
  const maxSubDue = addDays(today, 3);
  const dueSubs: DueSubscription[] = onTelegram || subs.error ? [] : (
    (subs.data ?? []) as Array<{
      title: string | null; amount: number | null; renewal_date: string | null; due_day: number | null; billing_cycle: string | null;
    }>
  ).flatMap((s) => {
    const title = String(s.title ?? "").trim();
    if (!title) return [];
    const cycle = String(s.billing_cycle ?? "MONTHLY").trim().toUpperCase();
    let due: string | null;
    if (cycle === "ONE_TIME") {
      const d = s.renewal_date ? String(s.renewal_date).slice(0, 10) : null;
      due = d && /^\d{4}-\d{2}-\d{2}$/.test(d) ? d : null;
    } else {
      due = nextRenewal(s.renewal_date, s.due_day, cycle, today);
    }
    if (!due || due < today || due > maxSubDue) return [];
    return [{ title, amount: s.amount === null ? null : Number(s.amount), renewal_date: due }];
  });
  const candidates = cardCandidates(snap, rankedNotes, isMinor, {
    medicines: (meds.data ?? []) as CardFacts["medicines"],
    bills: onTelegram ? [] : (dated.data ?? []) as DueBill[],
    subscriptions: dueSubs,
  });
  const past = (said.data ?? []) as PastCard[];
  const solved = solvedKeys(past, candidates, {
    money: Number.isFinite(snap?.available ?? NaN),
    medicines: !meds.error,
    bills: !dated.error,
    subscriptions: !subs.error,
  }, now);
  if (solved.length > 0) {
    const { error } = await sb.from("zad_insights").update({ expires_at: SOLVED })
      .eq("user_id", userId).in("dedupe_key", solved);
    if (error) console.error("[daily-cards] closing solved cards failed:", error.message);
  }
  return pickCards(candidates, past, now);
}
