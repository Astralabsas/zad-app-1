// 4.16: «عندي تعارض بين ميعاد الدكتور والامتحان» → خطة أولويات واحدة تتعرض للموافقة. قراءة بس: مابتنقلش ولا بتعدّل حاجة.
// خلف ZAD_PLAN_PRIORITY مقفول افتراضياً. المصدر: مواعيد وجرعات الأيام الـ٧ الجاية من حساب العميل.
import { type FamilyEvent, type Kind } from "../_shared/priorityPlan.ts";

export const priorityPlanEnabled = (): boolean => Deno.env.get("ZAD_PRIORITY_PLAN") === "1";


export const PRIORITY_PLAN_INTENT = /تعارض|يتعارض|متعارض|ميعاد.{0,25}(مع|و).{0,25}(امتحان|دوا|درس)|موعد.{0,25}(مع|و).{0,25}(امتحان|دوا|درس)/;

type ApptRow = { id: string; title: string; starts_at: string; kind?: string | null; for_person?: string | null };
type DoseRow = { id: string; scheduled_at: string; status?: string | null };

const APPT_MIN = 60;
const DOSE_MIN = 15;
const HEALTH_KIND = /doctor|clinic|health|dental|lab|medical|hospital/i;

const plus = (iso: string, min: number) => new Date(Date.parse(iso) + min * 60_000).toISOString();

/** shortcut: مواعيد من kind نصي حر (health لو فيه كلمة صحة، school لو فيه school/exam، غير كده other)، والمدة ساعة ثابتة؛ الجدول الدراسي مش داخل لسه. */
export function eventsFromRows(appts: ApptRow[], doses: DoseRow[]): FamilyEvent[] {
  const out: FamilyEvent[] = [];
  for (const a of appts) {
    if (!a.starts_at || Number.isNaN(Date.parse(a.starts_at))) continue;
    const k = String(a.kind ?? "");
    const kind: Kind = HEALTH_KIND.test(k) ? "health" : /school|exam/i.test(k) ? "school" : "other";
    out.push({ id: `a:${a.id}`, title: a.title, person: a.for_person ?? "", kind, start: a.starts_at, end: plus(a.starts_at, APPT_MIN), movable: kind !== "school" });
  }
  for (const d of doses) {
    if (d.status && d.status !== "pending") continue;
    if (!d.scheduled_at || Number.isNaN(Date.parse(d.scheduled_at))) continue;
    out.push({ id: `d:${d.id}`, title: "جرعة دواء", person: "", kind: "medicine", start: d.scheduled_at, end: plus(d.scheduled_at, DOSE_MIN), movable: false });
  }
  return out;
}
