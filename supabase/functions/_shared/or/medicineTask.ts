// سلسلة الدوا (E27c فوق E10/E15): دوال خالصة من غير شبكة. القرار «نفتح مهمة للمسؤول ولا لأ» والنص والكمية المقترحة.
// الحساب بنفس medicineRunOut (الرصيد ÷ الجرعات × الوحدات) وshouldReorder بتاع E10 فالأرقام ماتختلفش. الميزانية بـplanMessages:
// مهمة الدوا بتصرف ٢ وحدة انتباه من ٣ في اليوم للمسؤول (يعني واحدة، والتانية بتستنى بكرة)، إلا اللي هيخلص النهارده فمستعجل
// وبيعدّي من الميزانية. ساعات الهدوء: مفيش مهمة جديدة فيها. المسؤول والخصوصية بيتقرروا في السيرفر (zad_medicine_task_candidates).
import { isQuietHourIn, type QuietWindow } from "../../zad-brain/shared.ts";
import { medicineRunOut } from "./medicineRunOut.ts";
import { type NearPharmacy } from "./pharmacyShortage.ts";
import { shouldReorder } from "./pharmacyStock.ts";
import { toStockInput } from "./pharmacyShortage.ts";
import { planMessages } from "./attentionBudget.ts";

export const TASK_COST = 2;
export const DAILY_TASK_BUDGET = 3;
/** كمية التوريد المقترحة: شهر جرعات (المسؤول يعدّلها لو الباكو غير كده). */
export const SUGGESTED_SUPPLY_DAYS = 30;

export interface TaskCandidate {
  item_id: string;
  item_name: string;
  remaining_quantity: number | null;
  daily_dose_count: number | null;
  units_per_dose?: number | null;
  responsible_user: string;
  self_managed: boolean;
  person: string | null;
  /** مهام دوا اتفتحت للمسؤول ده آخر ٢٠ ساعة. */
  sent_today: number;
  tz: string;
  localHour: number;
  quiet: QuietWindow;
  /** التاريخ المدني عند المسؤول (YYYY-MM-DD). */
  today: string;
}

export interface TaskPlanLine {
  candidate: TaskCandidate;
  daysLeft: number;
  /** false = الأيام تقدير بواحدة في الجرعة، ومابتتقالش في الرسالة. */
  daysKnown: boolean;
  suggestedQty: number;
}

/** أيام الدوا الكاملة المتبقية بتاريخ المسؤول، ومعاها الكمية المقترحة. null = مش قرب يخلص أو مفيش جدول. */
export function medicineTaskLine(c: TaskCandidate): TaskPlanLine | null {
  const input = toStockInput({
    id: c.item_id, name: c.item_name, remaining_quantity: c.remaining_quantity,
    daily_dose_count: c.daily_dose_count, units_per_dose: c.units_per_dose,
  });
  if (!input || !shouldReorder(input)) return null;
  const run = medicineRunOut(
    { name: c.item_name, remaining_quantity: c.remaining_quantity, daily_dose_count: c.daily_dose_count, units_per_dose: c.units_per_dose },
    c.today,
  );
  if (!run) return null;
  return { candidate: c, daysLeft: run.daysLeft, daysKnown: run.daysKnown, suggestedQty: Math.max(1, Math.ceil(run.dailyUnits * SUGGESTED_SUPPLY_DAYS)) };
}

/**
 * اللي يتفتحله مهمة النهارده. كل مسؤول ليه ميزانية لوحده (sent_today بتخصم منها)، واللي هيخلص النهارده بيعدّي منها.
 * مرتبين بالأقرب. مفيش مسؤول بيطلع منه أكتر من المهام اللي الميزانية بتسمح بيها.
 */
export function planMedicineTasks(cands: readonly TaskCandidate[]): TaskPlanLine[] {
  const byUser = new Map<string, TaskPlanLine[]>();
  for (const c of cands) {
    if (isQuietHourIn(c.localHour, c.quiet)) continue;
    const line = medicineTaskLine(c);
    if (!line) continue;
    const list = byUser.get(c.responsible_user) ?? [];
    list.push(line);
    byUser.set(c.responsible_user, list);
  }
  const out: TaskPlanLine[] = [];
  for (const [, lines] of byUser) {
    lines.sort((a, b) => a.daysLeft - b.daysLeft || a.candidate.item_name.localeCompare(b.candidate.item_name));
    const spent = Math.max(0, Number(lines[0].candidate.sent_today) || 0) * TASK_COST;
    const plan = planMessages(
      lines.map((l) => ({ id: l.candidate.item_id, value: Math.max(1, 10 - l.daysLeft), cost: TASK_COST, critical: l.daysLeft <= 0 })),
      Math.max(0, DAILY_TASK_BUDGET - spent),
    );
    const sent = new Set(plan.send);
    for (const l of lines) if (sent.has(l.candidate.item_id)) out.push(l);
  }
  return out;
}

function daysText(days: number): string {
  if (days <= 0) return "هيخلص النهارده";
  if (days === 1) return "هيخلص بكرة";
  return `هيخلص بعد ${days} يوم`;
}

/** كلام زادو في الشات والإشعار: بيقترح ومابينفذش، والقرار للمسؤول. من غير إيموجي. الصيدلية مش مضمونة (مفيش موقع = من غيرها). */
export function medicineTaskMessage(l: TaskPlanLine, nearest: readonly NearPharmacy[]): string {
  const c = l.candidate;
  const who = c.person && c.person.trim() ? ` (${c.person.trim()})` : "";
  const head = `${c.item_name.trim()}${who} ${l.daysKnown ? daysText(l.daysLeft) : "قرب يخلص، ومش معروف بيكفي كام يوم"}.`;
  const shop = nearest.length === 0
    ? ""
    : ` أقرب صيدلية: ${nearest[0].name} على بعد ${nearest[0].meters} متر.`;
  const tail = c.self_managed
    ? " ضفتها في مهامك: لما تجيبه سجّل التوريد."
    : " اقترحت إنك تجيبه: اقبل المهمة، ولما تجيبه سجّل التوريد.";
  return `${head}${shop}${tail}`;
}

export function medicineTaskDedupeKey(itemId: string, today: string): string {
  return `pharmacy_task:${itemId}:${today}`;
}

export const TASK_PUSH_TITLE = "دوا محتاج تجيبه";

/** YYYY-MM-DD بتوقيت tz. لو الـtz مش معروفة: UTC. */
export function civilDateIn(tz: string, nowMs: number): string {
  try {
    return new Intl.DateTimeFormat("en-CA", { timeZone: tz, year: "numeric", month: "2-digit", day: "2-digit" }).format(new Date(nowMs));
  } catch {
    return new Date(nowMs).toISOString().slice(0, 10);
  }
}
