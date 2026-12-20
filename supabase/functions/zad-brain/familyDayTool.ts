// 8.2: «رتّبلي يوم العيلة»: مواعيد العميل ومشاوير سواق البيت في يوم، والتعارض بينهم، واقتراح ترتيب. قراءة بس.
// المواعيد مالهاش مشاركة بين الأفراد، فبنقرا مواعيد المنادي لوحده وعمرنا ما نكشف ميعاد حد تاني.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { buildMemberAgentHandoff, familyMeshEnabled, isMinorMeshMember, type MeshMember } from "../_shared/familyAgentMesh.ts";
import { needsTwoOk, twoOkAbove, twoOkNote } from "../_shared/houseRules.ts";
import type { FamilyOrProblem, TaskAssignment } from "../_shared/familyOrOptimizer.ts";
import { isMinorAccount } from "../_shared/minor.ts";
import { buildFamilyDay, type DayAppt, type DayDriver, type DayTrip } from "../_shared/or/familyDay.ts";
import { clock, familyDayText } from "../_shared/or/familyDayText.ts";
import { isSurprise, RELAY_TEXT_MAX } from "./execFamilyRelay.ts";
import { type HandoffPort, supabaseHandoffPort } from "./execMemberHandoff.ts";
import { isExplicitApproval } from "./memberGoalWiring.ts";
import type { RunContext } from "./validators.ts";
import { solveFamilyScheduleConflictsMilp } from "../_shared/or/familyMilp.ts";

export const FAMILY_DAY_INTENT =
  /(رتب|نظم|ظبط)\S*.{0,20}(يوم|بكره|النهارده|مشاوير|مواعيد)|(تعارض|متعارض|يتعارض|بيخبط|تخبط).{0,30}(مواعيد|مشاوير|مشوار|ميعاد|سواق)|(مواعيد|مشاوير|مشوار|ميعاد).{0,30}(تعارض|متعارض|يتعارض|بيخبط|تخبط)/;

/** كل فرد بالغ تاني ليه ميعاد في الخطة: سطر لكل ميعاد بتاعه هو بس (for_person)، ومفيش حاجة عن فرد تاني. */
export interface MemberPart { userId: string; alias: string; lines: string[] }

const plain = (s: string) =>
  s.replace(/[\u064B-\u065F\u0670]/g, "").replace(/[أإآ]/g, "ا").replace(/ى/g, "ي").replace(/ة/g, "ه").trim().toLowerCase().replace(/^ال/, "");

const LINE_BY_ACTION: Record<string, (t: string, at: string) => string> = {
  keep: (t, at) => `«${t}» الساعة ${at}`,
  shift: (t, at) => `«${t}» اتقترح ينتقل لـ${at}`,
  delegate_transport: (t, at) => `«${t}» الساعة ${at} بتوصيلة خارجية`,
  defer: (t) => `«${t}» اتقترح يتأجل ليوم تاني`,
};

/** الفرد الوحيد (غير المنادي) اللي اسمه المستعار يطابق الاسم: صفر أو اتنين = null. */
export function uniqueMember(name: string | null | undefined, home: { sender: MeshMember; members: MeshMember[] }): MeshMember | null {
  const who = plain(name ?? "");
  if (!who) return null;
  const hit = home.members.filter((m) => m.userId !== home.sender.userId && plain(String(m.alias ?? "")) === who);
  return hit.length === 1 ? hit[0] : null;
}

export function memberParts(day: string, assignments: readonly TaskAssignment[], home: { sender: MeshMember; members: MeshMember[] }) {
  const adults = new Map<string, MemberPart>(), minors: string[] = [];
  for (const a of assignments) {
    if (!a.taskId.startsWith("appt:")) continue;
    const m = uniqueMember(a.subjectName, home);
    if (!m) continue;
    const name = m.alias ?? a.subjectName;
    if (isMinorMeshMember(m)) { if (!minors.includes(name)) minors.push(name); continue; }
    if (isSurprise(a.taskTitle)) continue;
    const part = adults.get(m.userId) ?? { userId: m.userId, alias: name, lines: [] };
    part.lines.push((LINE_BY_ACTION[a.action] ?? LINE_BY_ACTION.keep)(a.taskTitle, clock(a.assignedStartMin)));
    adults.set(m.userId, part);
  }
  const parts = [...adults.values()].sort((x, y) => x.userId < y.userId ? -1 : 1);
  // مفتاح الخطة: يتغيّر لو أي جزء اتغيّر، فالموافقة بتاعة خطة معيّنة مش أي خطة.
  let h = 2166136261;
  for (const c of `${day}|${parts.map((p) => `${p.userId}:${p.lines.join("/")}`).join("|")}`) h = Math.imul(h ^ c.charCodeAt(0), 16777619) >>> 0;
  return { parts, minors, key: h.toString(36) };
}

/** تأكيد إن الجزء ده ماتبعتش قبل كده: null لو ماقدرناش نتأكد. */
export interface DayHandoffPort extends HandoffPort {
  sent(fromUser: string, toUser: string, planKey: string): Promise<boolean | null>;
}

export function supabaseDayPort(sb: SupabaseClient): DayHandoffPort {
  return {
    ...supabaseHandoffPort(sb),
    async sent(fromUser, toUser, planKey) {
      const { data, error } = await sb.from("zad_agent_handoffs").select("id").eq("from_user_id", fromUser).eq("to_user_id", toUser)
        .eq("payload->>plan_key", planKey).neq("status", "expired").limit(1);
      return error ? null : (data ?? []).length > 0;
    },
  };
}

type Home = { sender: MeshMember; members: MeshMember[] };
type DayBuilt = { family: string; problem: FamilyOrProblem; assignments: TaskAssignment[]; collisions: Parameters<typeof familyDayText>[0] };

/** الحساب نفسه للعرض وللتنفيذ: التنفيذ بيعيده بدل ما يصدّق اللي الموديل بيقوله. */
async function buildDay(sb: SupabaseClient, userId: string, day: string, noon: number, home: Home | null): Promise<string | DayBuilt> {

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
    members: home ? home.members.filter((m) => m.userId !== userId) : [],
  });
  // الميعاد اللي for_person بتاعه يطابق فرد واحد بالظبط بيتربط بيه، فأوقات راحته ما بتتخبطش. غير كده زي ما هو.
  if (home) {
    problem.tasks = problem.tasks.map((t) => {
      const m = t.id.startsWith("appt:") ? uniqueMember(t.subjectName, home) : null;
      return m ? { ...t, participantUserIds: [m.userId] } : t;
    });
  }
  if (problem.tasks.length === 0) return familyDayText([], [], 0);
  const solved = await solveFamilyScheduleConflictsMilp(problem); // ZAD_OR_MILP: OFF = نفس المحرك
  if (!solved.ok) return `مرفوض: ${solved.messageAr}`;
  return { family: me.family_id, problem, assignments: solved.optimalPlan.assignments, collisions: solved.collisions };
}

export async function execFamilyDay(
  sb: SupabaseClient, userId: string, input: Record<string, unknown>, ctx?: RunContext, port: DayHandoffPort = supabaseDayPort(sb),
): Promise<string> {
  if (!familyMeshEnabled()) return "مرفوض: ترتيب يوم العيلة مش متاح دلوقتي.";
  const action = String(input?.action ?? "plan");
  if (action !== "plan" && action !== "apply") return "مرفوض: action لازم plan أو apply.";
  const day = String(input?.day ?? "").trim();
  const noon = Date.parse(`${day}T12:00:00Z`);
  if (!/^\d{4}-\d{2}-\d{2}$/.test(day) || !Number.isFinite(noon)) return "مرفوض: day لازم YYYY-MM-DD.";
  if (action === "apply" && !isExplicitApproval(ctx?.said)) {
    return "مرفوض: لازم موافقة العميل الصريحة في رسالته الحالية. اعرض الخطة (action=plan) واسأله الأول.";
  }
  // قراءة الأعضاء فشلت أو فاضية: الخطة زي الأول (home=null).
  const home = await port.household(userId).catch(() => null);
  const built = await buildDay(sb, userId, day, noon, home);
  if (typeof built === "string") return action === "apply" && !built.startsWith("مرفوض") ? "مرفوض: مفيش خطة ليوم ده تتبعت." : built;
  const { assignments, problem } = built;

  // 9.2: بند تكلفته من حد البيت وطالع محتاج مسؤولين اتنين، فالخطة ماتتقدمش على إنها متقررة.
  const line = await twoOkAbove(sb, built.family);
  const over = assignments.filter((a) => needsTwoOk(line, a.totalCost));
  const rule = over.length ? `\n${over.map((a) => `«${a.taskTitle}» (${a.totalCost})`).join("، ")}: ${twoOkNote(line!)}` : "";

  const { parts, minors, key } = home ? memberParts(day, assignments, home) : { parts: [], minors: [], key: "" };

  if (action === "plan") {
    const text = familyDayText(built.collisions, assignments, problem.tasks.length) + rule;
    if (parts.length === 0) return text;
    return `${text}\nأجزاء الأفراد: ${parts.map((p) => `${p.alias}: ${p.lines.join("، ")}`).join(" | ")}.` +
      ` لو العميل وافق يتبعت لكل فرد جزؤه: نادي plan_family_day بـaction=apply وplan_key=${key} وday=${day}. ماتقولش إنها اتبعتت قبل النداء.`;
  }
  if (parts.length === 0) return "مرفوض: مفيش جزء لفرد بالغ تاني من العيلة يتبعت له في الخطة دي.";
  if (String(input?.plan_key ?? "") !== key) return "مرفوض: الخطة اتغيّرت من وقت ما اتعرضت. اعرضها من جديد (action=plan) وخد موافقته عليها.";

  const sent: string[] = [], already: string[] = [], failed: string[] = [];
  const nowIso = new Date().toISOString();
  for (const p of parts) {
    try {
      const dup = await port.sent(userId, p.userId, key);
      if (dup === null) { failed.push(`${p.alias} (مقدرتش أتأكد إنها ماتبعتتش قبل كده)`); continue; }
      if (dup) { already.push(p.alias); continue; }
      const built2 = buildMemberAgentHandoff({
        sender: home!.sender, members: home!.members, targetHint: p.alias,
        message: `خطة يوم ${day}:\n- ${p.lines.join("\n- ")}`.slice(0, RELAY_TEXT_MAX),
        handoffKind: "reminder", domain: "reminder", enableCalmMediation: false,
        extraPayload: { deliver_at: nowIso, plan_key: key },
      });
      if (!built2.ok) { failed.push(`${p.alias} (${built2.messageAr})`); continue; }
      const err = await port.insert(built2.handoff);
      if (err) failed.push(`${p.alias} (${err})`); else sent.push(p.alias);
    } catch (e) {
      failed.push(`${p.alias} (${e instanceof Error ? e.message : "خطأ"})`);
    }
  }
  if (sent.length && ctx) ctx.mutationCount++;
  const out = [`اتسجّل للتوصيل (لسه ماوصلش، بيوصل لوحده على وكيل كل فرد خلال دقايق): ${sent.join("، ") || "ولا حد"}.`];
  if (already.length) out.push(`كان متسجّل قبل كده من نفس الخطة ومااتبعتش تاني: ${already.join("، ")}.`);
  if (failed.length) out.push(`فشل التسجيل لـ: ${failed.join("، ")}. ماتقولش إنه اتبعت لهم.`);
  if (minors.length) out.push(`مااتبعتش لقاصر: ${minors.join("، ")}.`);
  return out.join("\n") + rule;
}
