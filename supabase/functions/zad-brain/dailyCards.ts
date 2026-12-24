// dailyCards.ts — كروت الصبح من القواعد، من غير موديل (قرار المالك ٢٠٢٦-١٢-٢٤).
//
// التحليل اليومي كان بيسأل الموديل بحوالي ٢٧ ألف توكن لكل حساب عشان يقول حاجات اللقطة وملاحظات الفريق
// عارفاها أصلاً، وبمفتاح مخترع كل مرة (نفس الدوا تحت تسع مفاتيح). هنا: نفس الحقيقة = نفس المفتاح.

import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { daysText, medicineCards, type MedicineRow, type StaffCard, staffCard, type StaffNote } from "./staff.ts";

export interface DailyCard {
  tool: "emit_insight" | "ask_user";
  input: Record<string, unknown> & { dedupe_key: string; title: string; body: string };
}

/** التزام بموعد واحد (due_date من غير due_day) — فحص الأيجنت اليومي مابيشوفوش. */
export interface DueBill {
  title: string;
  amount: number | null;
  days_left: number;
}

export interface CardFacts {
  medicines?: MedicineRow[];
  bills?: DueBill[];
}

export interface PastCard {
  dedupe_key: string | null;
  body: string | null;
  updated_at: string | null;
}

export const DAILY_CARDS_MAX = 3;
export const REPEAT_QUIET_DAYS = 7;
/** ملاحظات من المرسل ده فلوس — مش لحساب طفل. */
const MONEY_SENDERS = new Set(["finance"]);

const amountOf = (n: number) => String(Math.round(n * 100) / 100);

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
  const cur = snap?.currency && snap.currency !== "غير معروف" ? ` ${snap.currency}` : "";
  const rescue = snap?.rescue;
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
        [...names].sort().join("|"),
        "الفلوس مش مكفية الالتزامات",
        `ناقص ${amountOf(rescue.shortfall)}${cur} عشان تغطي ${names.slice(0, 2).join("، ")}` +
          `${names.length > 2 ? " وغيرهم" : ""}${due ? ` قبل ${due}` : ""}. ${first}`,
      ),
      { kind: "alert", ...critical, ...extra },
    );
  }
  if (available >= 0) return null;
  const left = Number(snap?.cycle?.days_left);
  return emit(
    staffCard(
      "money_negative",
      "",
      "المتاح بقى تحت الصفر",
      `المتاح ناقص ${amountOf(-available)}${cur}${left > 0 ? ` وفاضل ${daysText(left)} على آخر الدورة` : ""}. ` +
        "نراجع أكبر المصاريف مع بعض؟",
    ),
    { kind: "alert", ...critical, ...extra },
  );
}

/** سؤال واحد جاهز من اللقطة: التزام، وبعدين يوم المرتب، وبعدين الكاش. */
// deno-lint-ignore no-explicit-any
function readyQuestion(snap: any, dismissed: ReadonlySet<string>): DailyCard | null {
  const cur = snap?.currency && snap.currency !== "غير معروف" ? ` ${snap.currency}` : "";
  const ob = snap?.obligation_detection;
  if (ob?.needs_ask && ob.title && ob.amount && ob.dedupe_key && !dismissed.has(ob.dedupe_key)) {
    return ask({
      key: ob.dedupe_key,
      title: "ده التزام ثابت؟",
      body: `بشوف «${ob.title}» بيتكرر بحوالي ${amountOf(ob.amount)}${cur}` +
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
      body: `حسب السحب والمصاريف المسجلة معاك كاش حوالي ${amountOf(cash.cash_on_hand)}${cur}. الفعلي كام؟`,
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
  // الكارت بيعيش لحد ما ييجي دور تكراره، وبعدين يختفي لوحده لو الحقيقة اتغيرت.
  const until = /^\d{4}-\d{2}-\d{2}$/.test(today)
    ? { valid_until: new Date(Date.parse(today) + (REPEAT_QUIET_DAYS - 1) * 86_400_000).toISOString().slice(0, 10) }
    : {};
  const dismissed = new Set<string>(snap?.dismissed_keys ?? []);
  const cards: DailyCard[] = [];

  if (!isMinor) {
    const money = moneyCard(snap, until);
    if (money) cards.push(money);
  }

  // critical بيتقبل بس لو اللقطة نفسها شايفة دوا قليل (validators.ts).
  const lowSeen = (snap?.upcoming ?? []).some((u: { type?: string }) => u.type === "medication_low");
  for (const m of medicineCards(facts.medicines ?? [])) {
    cards.push(emit(m.card, { kind: "alert", ...(m.out && lowSeen ? { priority: "critical" } : {}), ...until }));
  }

  if (!isMinor) {
    const cur = snap?.currency && snap.currency !== "غير معروف" ? ` ${snap.currency}` : "";
    for (const b of facts.bills ?? []) {
      const when = b.days_left <= 0 ? "النهارده" : `بعد ${daysText(b.days_left)}`;
      cards.push(emit(
        staffCard(
          "bill_due",
          b.title,
          "ميعاد دفع قرب",
          `«${b.title}» ميعاده ${when}${b.amount ? `: ${amountOf(b.amount)}${cur}` : " (خلال 2 يوم)"}. اتدفع ولا لسه؟`,
        ),
        { kind: "alert", ...until },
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
const shortBy = (body: string) => Number(/ناقص ([0-9]+(?:\.[0-9]+)?)/.exec(body)?.[1] ?? NaN);

/** نفس المفتاح، بس الخبر بقى أسوأ: الفلوس نقصت أكتر، أو الدوا اللي كان قرب يخلص خلص. */
export function gotWorse(key: string, body: string, before: string): boolean {
  if (key.startsWith("money_")) return shortBy(body) > shortBy(before);
  if (key.startsWith("medicine_")) return body.includes("والمتسجل منه 0") && !before.includes("والمتسجل منه 0");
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
    const recent = old?.updated_at && now - Date.parse(old.updated_at) < REPEAT_QUIET_DAYS * 86_400_000;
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

/** يقرا الأدوية والالتزامات ذات الموعد الواحد، وصفوف الكروت اللي بنفس المفاتيح مرة واحدة، ويرجّع كروت النهارده. */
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
  const horizon = new Date(Date.parse(today) + 2 * 86_400_000).toISOString().slice(0, 10);
  const [meds, dated, chats] = await Promise.all([
    sb.from("zad_pharmacy_items")
      .select("name,for_person,remaining_quantity,is_recurring,daily_dose_count,units_per_dose")
      .eq("user_id", userId),
    // اللي ليه due_day فحص الأيجنت اليومي (bill_reminder) بيعلنه، فمانكرروش.
    sb.from("zad_obligations").select("title,amount,due_date").eq("user_id", userId).eq("active", true)
      .is("due_day", null).gte("due_date", today).lte("due_date", horizon),
    // والمربوط بتليجرام البوت بيبعتله كل التزام خلال ٣ أيام (runDailySubscriptionAlerts).
    sb.from("telegram_bindings").select("chat_id").eq("user_id", userId).limit(1),
  ]);
  const onTelegram = ((chats.data ?? []) as Array<{ chat_id: unknown }>).some((b) => b.chat_id != null);
  const bills = onTelegram ? [] : ((dated.data ?? []) as Array<{ title: string; amount: number | null; due_date: string }>)
    .map((o) => ({
      title: o.title,
      amount: o.amount,
      days_left: Math.round((Date.parse(o.due_date) - Date.parse(today)) / 86_400_000),
    }));
  const candidates = cardCandidates(snap, rankedNotes, isMinor, {
    medicines: (meds.data ?? []) as CardFacts["medicines"],
    bills,
  });
  if (candidates.length === 0) return [];
  const { data: past, error } = await sb.from("zad_insights").select("dedupe_key,body,updated_at")
    .eq("user_id", userId).in("dedupe_key", candidates.map((c) => c.input.dedupe_key));
  // من غير معرفة اللي اتقال، السكوت أحسن من التكرار.
  if (error) {
    console.error("[daily-cards] insights read failed:", error.message);
    return [];
  }
  return pickCards(candidates, (past ?? []) as PastCard[], now);
}
