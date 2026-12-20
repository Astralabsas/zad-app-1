// 8.2: «رتّبلي يوم العيلة»: مواعيد العميل ومشاوير سواق البيت في يوم، والتعارض بينهم، واقتراح ترتيب. قراءة بس.
// المواعيد مالهاش مشاركة بين الأفراد، فبنقرا مواعيد المنادي لوحده وعمرنا ما نكشف ميعاد حد تاني.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { familyMeshEnabled } from "../_shared/familyAgentMesh.ts";
import { isMinorAccount } from "../_shared/minor.ts";
import { buildFamilyDay, type DayAppt, type DayDriver, type DayTrip } from "../_shared/or/familyDay.ts";
import { solveFamilyScheduleConflictsMilp } from "../_shared/or/familyMilp.ts";
import { familyDayText } from "../_shared/or/familyDayText.ts";

export const FAMILY_DAY_INTENT =
  /(رتب|نظم|ظبط)\S*.{0,20}(يوم|بكره|النهارده|مشاوير|مواعيد)|(تعارض|متعارض|يتعارض|بيخبط|تخبط).{0,30}(مواعيد|مشاوير|مشوار|ميعاد|سواق)|(مواعيد|مشاوير|مشوار|ميعاد).{0,30}(تعارض|متعارض|يتعارض|بيخبط|تخبط)/;

export async function execFamilyDay(sb: SupabaseClient, userId: string, input: Record<string, unknown>): Promise<string> {
  if (!familyMeshEnabled()) return "مرفوض: ترتيب يوم العيلة مش متاح دلوقتي.";
  const day = String(input?.day ?? "").trim();
  const noon = Date.parse(`${day}T12:00:00Z`);
  if (!/^\d{4}-\d{2}-\d{2}$/.test(day) || !Number.isFinite(noon)) return "مرفوض: day لازم YYYY-MM-DD.";

  const { data: me, error: meErr } = await sb.from("family_members").select("family_id,role")
    .eq("user_id", userId).eq("is_home", true).maybeSingle();
  if (meErr || !me?.family_id) return "مرفوض: مش لاقي عيلتك.";
  if (await isMinorAccount(sb, userId, me.role)) return "مرفوض: ده حساب طفل/قاصر.";

  // يوم ونص قبل وبعد: أي منطقة زمنية جواهم، وbuildFamilyDay بيسيب اليوم المحلي بس.
  const from = new Date(noon - 36 * 3_600_000).toISOString(), to = new Date(noon + 36 * 3_600_000).toISOString();
  const { data: user } = await sb.from("zad_users").select("timezone,country").eq("id", userId).maybeSingle();
  const timeZone = user?.timezone ||
    String((await sb.rpc("zad_market_timezone", { p_country: user?.country ?? null })).data ?? "") || "Africa/Cairo";
  const [appts, trips, drivers, state] = await Promise.all([
    sb.from("zad_appointments").select("id,title,kind,starts_at,for_person,expected_cost").eq("user_id", userId)
      .eq("status", "upcoming").gte("starts_at", from).lte("starts_at", to).limit(30),
    sb.from("zad_trips").select("id,title,at,staff_id").eq("family_id", me.family_id).eq("status", "pending")
      .gte("at", from).lte("at", to).limit(30),
    sb.from("zad_household_staff").select("id,label").eq("family_id", me.family_id).eq("kind", "driver").not("user_id", "is", null).limit(10),
    sb.rpc("zad_budget_state", { p_user: userId, p_tz: timeZone }),
  ]);
  if (appts.error || trips.error || drivers.error) return "مرفوض: مقدرتش أقرا مواعيد اليوم ده، جرّب تاني.";

  const budget = state.error ? null : state.data as { available?: number | null; currency?: string | null } | null;
  const problem = buildFamilyDay({
    familyId: me.family_id, me: userId, day, timeZone,
    appts: (appts.data ?? []) as DayAppt[], trips: (trips.data ?? []) as DayTrip[], drivers: (drivers.data ?? []) as DayDriver[],
    available: budget?.available ?? null, currency: budget?.currency ?? "",
  });
  if (problem.tasks.length === 0) return familyDayText([], [], 0);
  const solved = await solveFamilyScheduleConflictsMilp(problem); // ZAD_OR_MILP: OFF = نفس المحرك
  if (!solved.ok) return `مرفوض: ${solved.messageAr}`;
  return familyDayText(solved.collisions, solved.optimalPlan.assignments, problem.tasks.length);
}
