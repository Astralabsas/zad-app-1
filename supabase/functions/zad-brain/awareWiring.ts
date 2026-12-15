// 4.22: «زاد واعي مش منبّه». سطر واحد هادي لكل عميل: أهم حاجة طالعة من إشارات موجودة (تعارض مواعيد ٤٨ ساعة، دوا قرّب يخلص).
// خلف ZAD_AWARE (مقفول). بيركب على كرون الساعة (run_wake_suggestions)؛ بيعدّي من pushToDevice فسقف الانتباه بيتطبق. مابينفّذش حاجة، بيقترح.
// shortcut: مفيش LLM؛ المال (شهر-نهاية) مش على main لسه، والمخزون عنده رسالته (ZAD_STOCK_ASK) فمش بنكررها. mutedKinds فاضية لحد ما يبقى فيه إعداد.
// «قيل» = صف في zad_attention_sends بقناة `aware:<key>` و critical=true (مابيتحسبش في السقف). المفتاح من أرقام ومعرّفات بس، من غير نص.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { type Candidate, type Context, awarePick } from "../_shared/awarePick.ts";
import { priorityPlan } from "../_shared/priorityPlan.ts";
import { eventsFromRows } from "./priorityPlanTool.ts";
import { quietWindowOf } from "./shared.ts";
import { careNudge, dueChecks } from "../_shared/carePlans.ts";
import { doubtAsk, type Oddity } from "../_shared/doubtAsk.ts";
import { foresee } from "../_shared/foresee.ts";
import { paydayHint } from "../_shared/payday.ts";
import { unexplainedGap } from "../_shared/unexplainedGap.ts";
import { boundedAct } from "../_shared/boundedAct.ts";
import { careEnabled, loadCareRaw } from "./careContext.ts";

export const awareEnabled = (get: (k: string) => string | undefined = (k) => Deno.env.get(k)): boolean => get("ZAD_AWARE") === "1";

const DAY = 86_400_000;
const CAP = 6;
const nf = (n: number) => String(n).replace(/\d/g, (d) => "٠١٢٣٤٥٦٧٨٩"[Number(d)]);

type Appt = Parameters<typeof eventsFromRows>[0];
type Dose = Parameters<typeof eventsFromRows>[1];
export type Med = { id: string; name: string; remaining_quantity: number | null; daily_dose_count: number | null; units_per_dose: number | null };

export function buildCandidates(appts: Appt, doses: Dose, meds: Med[], now: Date, care: { title: string; body: string } | null = null, money: Candidate[] = []): Candidate[] {
  const out: Candidate[] = [...money];
  // 2.10: متابعة الحالة المزمنة للشخص نفسه (نص careNudge «اسأل دكتورك»، من غير رقم ولا تشخيص). pushToDevice بيمرّره على guardHealthInference/guardGlucose.
  if (care) out.push({ key: `health:care:${now.toISOString().slice(0, 10)}`, kind: "health", text: care.body, value: 0.7, urgency: 0.5, confidence: 0.8, reasons: ["متابعة دورية مستحقة"], alternatives: [] });
  const horizon = now.getTime() + 2 * DAY;
  const events = eventsFromRows(appts, doses).filter((e) => Date.parse(e.start) <= horizon);
  const plan = priorityPlan(events);
  if (plan.clashes.length) {
    out.push({
      key: `schedule:clash:${plan.clashes.map((c) => c.join("+")).join(",")}`.slice(0, 55), kind: "schedule", text: plan.summary,
      value: 0.8, urgency: 0.8, confidence: 0.9, reasons: ["مواعيد متداخلة في آخر ٤٨ ساعة"],
      alternatives: plan.move.map((m) => m.reason),
    });
  }
  for (const m of meds) {
    const perDay = (m.daily_dose_count ?? 0) * (m.units_per_dose ?? 1);
    if (!m.name || m.remaining_quantity == null || perDay <= 0) continue;
    const days = Math.floor(m.remaining_quantity / perDay);
    if (days > 3) continue;
    out.push({
      key: `health:low_med:${m.id}`.slice(0, 55), kind: "health",
      text: days <= 0 ? `${m.name} خلص أو على وشك.` : `${m.name} باقي منه حوالي ${nf(days)} ${days <= 2 ? "يوم" : "أيام"}.`,
      value: 0.7, urgency: days <= 1 ? 0.9 : 0.6, confidence: 0.8,
      reasons: ["الكمية المتبقية مقسومة على الجرعة اليومية"], alternatives: ["تجديد من الصيدلية"],
    });
  }
  return out;
}

export type Txn = { amount: number | null; is_expense: boolean | null; created_at: string; category: string | null; counts_toward_budget?: boolean | null; transfer_to?: string | null; merchant_name?: string | null; title?: string | null };

/** 4.23: كل فئة صرف، آخر ٧ أيام مقابل متوسط الأسبوع في الـ٤ أسابيع قبلها. التحويلات واللي برّه الميزانية مابتتحسبش. سؤال واحد لكل فئة في الشهر. */
export function moneyOddities(txns: Txn[], now: Date): Oddity[] {
  const w = 7 * DAY, t = now.getTime(), cur: Record<string, number> = {}, prev: Record<string, number> = {};
  for (const x of txns) {
    const c = (x.category ?? "").trim(), age = t - Date.parse(x.created_at), a = Number(x.amount);
    if (!x.is_expense || x.counts_toward_budget === false || x.transfer_to || !c || !(a > 0) || age < 0 || age >= 5 * w) continue;
    const m = age < w ? cur : prev;
    m[c] = (m[c] ?? 0) + a;
  }
  // زيادة بس: النزول في الصرف مش حاجة نسأل عنها.
  return Object.keys(cur).filter((c) => cur[c] > (prev[c] ?? 0) / 4).map((c) => ({ key: `money:${c}:${now.toISOString().slice(0, 7)}`.slice(0, 55), kind: "money" as const, label: c, expected: (prev[c] ?? 0) / 4, actual: cur[c] ?? 0 }));
}

export function doubtCandidate(odds: Oddity[], askedKeys: string[]): Candidate[] {
  const a = doubtAsk(odds, askedKeys);
  return a ? [{ key: `doubt:${a.key}`.slice(0, 55), kind: "money", text: a.question, value: 0.6, urgency: 0.4, confidence: 0.7, reasons: ["صرف أعلى بكتير من المعتاد"], alternatives: a.options }] : [];
}

/** 4.28: الرصيد اليومي في آخر ٢١ يوم (الرصيد الحالي ناقص صافي الأيام اللي بعده)؛ لو بينزل بيخلص خلال ١٠ أيام. */
export function moneyForesight(txns: Txn[], balance: number, now: Date): Candidate[] {
  if (!Number.isFinite(balance)) return [];
  const net: number[] = Array(21).fill(0); // [i] = صافي اليوم اللي عمره i يوم
  for (const x of txns) {
    const i = Math.floor((now.getTime() - Date.parse(x.created_at)) / DAY), a = Number(x.amount);
    if (i >= 0 && i < 21 && a > 0) net[i] += x.is_expense ? -a : a;
  }
  let v = balance;
  const points = net.map((n, i) => { const p = { day: 20 - i, value: v }; v -= n; return p; });
  const f = foresee([{ key: "money", label: "الفلوس", points }], 10)[0];
  if (!f) return [];
  return [{
    key: `foresee:money:${now.toISOString().slice(0, 7)}`, kind: "money", text: `بالمعدّل ده الفلوس هتخلص بعد حوالي ${nf(f.daysLeft)} يوم.`,
    value: 0.65, urgency: f.daysLeft <= 3 ? 0.8 : 0.5, confidence: f.confidence, reasons: ["اتجاه الرصيد في آخر ٣ أسابيع"], alternatives: [],
  }];
}
const incomesOf = (txns: Txn[]) => txns.filter((x) => x.is_expense === false && Number(x.amount) > 0 && !x.transfer_to);

/** 4.29: القبض نزل قريب → نبدأ شهر جديد؟ الأداة اللي تفتح دورة/رصيد بداية مش موجودة في الشات، فالبدائل بس توجّه اليوزر يقول لزاد. مابيكتبش فلوس. */
export function paydayCandidate(txns: Txn[], cycleDay: number | null, anchoredAt: string | null, now: Date): Candidate[] {
  const inc = incomesOf(txns).map((x) => ({ amount: Number(x.amount), created_at: x.created_at }));
  const h = paydayHint(inc, cycleDay, anchoredAt, now);
  return h ? [{ key: `payday:${h.at.slice(0, 10)}`, kind: "money", text: `القبض نزل (${nf(h.amount)}). نبدأ شهر جديد ونرتّب الخطط عليه؟`, value: 0.8, urgency: 0.7, confidence: 0.85, reasons: ["دخل كبير نزل في آخر ٣ أيام"], alternatives: ["قول لزاد «ابدأ شهر جديد» أو «رصيدي دلوقتي كذا»"] }] : [];
}

/** 4.18: دخل من غير اسم ولا فئة (مش القبض) → سؤال واحد «جه منين؟». مفيش تاريخ رصيد، فالفجوة على جانب الدخل بس؛ يتوسّع لما يبقى فيه لقطات رصيد. */
export function gapCandidate(txns: Txn[], payAt: string | null, now: Date): Candidate[] {
  const x = incomesOf(txns).filter((t) => !(t.category ?? "").trim() && !(t.merchant_name ?? "").trim() && !(t.title ?? "").trim() && t.created_at.slice(0, 10) !== payAt && Date.parse(t.created_at) > now.getTime() - 3 * DAY)
    .sort((a, b) => Date.parse(b.created_at) - Date.parse(a.created_at))[0];
  const q = x ? unexplainedGap(0, Number(x.amount), [], x.created_at).question : null;
  return x && q ? [{ key: `gap:${x.created_at.slice(0, 10)}`, kind: "money", text: q, value: 0.55, urgency: 0.4, confidence: 0.7, reasons: ["دخل من غير تفاصيل"], alternatives: [] }] : [];
}

// shortcut: 4.25 whoTell مش متوصّل: مفيش جدول مقدّمي رعاية عام (جدول مقدّمي رعاية السكر ممنوع)، يتوصّل مع مجلس العيلة 4.26.
// shortcut: لو month-end قال نفس الكلام في نفس اليوم، awarePick بيختار سطر واحد بس؛ مفيش كشف تكرار.

/** The line sent, or null (nothing worth saying). Neutral Arabic, a question, never an action. */
export function awareLine(cands: Candidate[], ctx: Context): { key: string; text: string } | null {
  const p = awarePick(cands, ctx);
  return p ? { key: p.key, text: `${p.text} تحب نرتّبها؟` } : null;
}

export function hourIn(tz: string, now: Date): number {
  return Number(new Intl.DateTimeFormat("en-GB", { timeZone: tz, hour: "2-digit", hour12: false }).format(now)) % 24;
}

export type AwarePush = (userId: string, title: string, body: string) => Promise<string>;

export async function runAware(sb: SupabaseClient, push: AwarePush, now: Date = new Date()) {
  const { data: act } = await sb.rpc("zad_active_user_ids", { p_days: 7 });
  const ids = ((act ?? []) as Array<string | { zad_active_user_ids?: string }>).map((r) => typeof r === "string" ? r : String(r?.zad_active_user_ids ?? "")).filter(Boolean);
  const from = now.toISOString(), to = new Date(now.getTime() + 2 * DAY).toISOString();
  let sent = 0, skipped = 0;
  for (const uid of ids) {
    try {
      const [{ data: u }, { data: sends }, a, d, m] = await Promise.all([
        sb.from("zad_users").select("country,timezone,sleep_bed,sleep_wake,cycle_start_day,balance_anchored_at").eq("id", uid).maybeSingle(),
        sb.from("zad_attention_sends").select("channel,sent_at,critical,held").eq("user_id", uid).gte("sent_at", new Date(now.getTime() - 7 * DAY).toISOString()).limit(500),
        sb.from("zad_appointments").select("id,title,starts_at,kind,for_person").eq("user_id", uid).eq("status", "upcoming").gte("starts_at", from).lte("starts_at", to).limit(50),
        sb.from("zad_pharmacy_doses").select("id,scheduled_at,status").eq("user_id", uid).gte("scheduled_at", from).lte("scheduled_at", to).limit(100),
        sb.from("zad_pharmacy_items").select("id,name,remaining_quantity,daily_dose_count,units_per_dose").eq("user_id", uid).limit(100),
      ]);
      let care: { title: string; body: string } | null = null;
      if (careEnabled()) {
        const raw = await loadCareRaw(sb, uid);
        if (raw) care = careNudge(dueChecks(raw.conditions, raw.rows, now.toISOString().slice(0, 10)));
      }
      const said0 = ((sends ?? []) as { channel: string }[]).filter((r) => r.channel.startsWith("aware:")).map((r) => r.channel.slice(6));
      let money: Candidate[] = [];
      try {
        const { data: tx } = await sb.from("zad_transactions").select("amount,is_expense,category,created_at,counts_toward_budget,transfer_to,merchant_name,title").eq("user_id", uid)
          .gte("created_at", new Date(now.getTime() - 60 * DAY).toISOString()).limit(2000);
        const txns = (tx ?? []) as Txn[];
        money = doubtCandidate(moneyOddities(txns, now), said0.filter((k) => k.startsWith("doubt:")).map((k) => k.slice(6)));
        const { data: st } = await sb.rpc("zad_budget_state", { p_user: uid, p_tz: (u as { timezone?: string | null } | null)?.timezone || "UTC" });
        try {
          const ur = u as { cycle_start_day?: number | null; balance_anchored_at?: string | null } | null;
          const pay = paydayCandidate(txns, ur?.cycle_start_day ?? null, (st as { balance_anchored_at?: string | null } | null)?.balance_anchored_at ?? ur?.balance_anchored_at ?? null, now);
          money.push(...pay, ...gapCandidate(txns, pay.length ? pay[0].key.slice(7) : null, now));
        } catch (e) { console.error("[aware] payday failed:", (e as Error).message); }
        // remaining = null لو اليوزر ماحطّش رصيد بداية، فالتوقع بيتشال بدل ما يتحسب من صفر.
        const rem = (st as { remaining?: number | null } | null)?.remaining;
        if (rem != null) money.push(...moneyForesight(txns, Number(rem), now));
      } catch (e) { console.error("[aware] money failed:", (e as Error).message); }
      const row = u as { country?: string | null; timezone?: string | null; sleep_bed?: string | null; sleep_wake?: string | null } | null;
      let tz = row?.timezone || "";
      if (!tz) tz = String((await sb.rpc("zad_market_timezone", { p_country: row?.country ?? null })).data ?? "") || "Africa/Cairo";
      const rows = (sends ?? []) as { channel: string; sent_at: string; critical: boolean; held: boolean }[];
      const said = rows.filter((r) => r.channel.startsWith("aware:"));
      // سطر واحد في اليوم كحد أقصى.
      if (said.some((r) => Date.parse(r.sent_at) > now.getTime() - 20 * 3_600_000)) { skipped++; continue; }
      const win = quietWindowOf(row?.sleep_bed, row?.sleep_wake);
      const today = rows.filter((r) => !r.critical && !r.held && Date.parse(r.sent_at) > now.getTime() - DAY).length;
      const hNow = hourIn(tz, now);
      const quiet = win.start > win.end ? hNow >= win.start || hNow < win.end : hNow >= win.start && hNow < win.end;
      const cands = buildCandidates((a.data ?? []) as Appt, (d.data ?? []) as Dose, (m.data ?? []) as Med[], now, care, money)
        .filter((c) => boundedAct({ kind: "remind", reversible: true, confidence: c.confidence }, { autoKinds: ["remind"], maxAutoSpend: 0, quiet }) !== "skip");
      const line = awareLine(cands, {
        nowHour: hourIn(tz, now), sleepFrom: win.start, sleepTo: win.end, capLeft: CAP - today,
        saidKeys: said.map((r) => r.channel.slice(6)), mutedKinds: [],
      });
      if (!line) { skipped++; continue; }
      if ((await push(uid, "زاد", line.text)) === "sent") {
        await sb.from("zad_attention_sends").insert({ user_id: uid, channel: `aware:${line.key}`, critical: true });
        sent++;
      } else skipped++;
    } catch (e) { console.error("[aware] user failed:", (e as Error).message); skipped++; }
  }
  return { users: ids.length, sent, skipped };
}
