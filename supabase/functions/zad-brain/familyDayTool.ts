// 8.2: «رتّبلي يوم العيلة»: مواعيد العميل ومشاوير سواق البيت في يوم، والتعارض بينهم، واقتراح ترتيب. قراءة بس.
// المواعيد مالهاش مشاركة بين الأفراد، فبنقرا مواعيد المنادي لوحده وعمرنا ما نكشف ميعاد حد تاني.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { buildMemberAgentHandoff, familyMeshEnabled, isMinorMeshMember, type MeshMember, type ProtectedLifeBlock, resolveMemberLifeProfile } from "../_shared/familyAgentMesh.ts";
import { needsTwoOk, twoOkAbove, twoOkNote } from "../_shared/houseRules.ts";
import type { FamilyOrProblem, FamilyOrTask, TaskAssignment } from "../_shared/familyOrOptimizer.ts";
import { freeAdult, type Slot } from "../_shared/freeAdult.ts";
import { loadFamilyScope } from "../_shared/familyScope.ts";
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

export function memberParts(day: string, assignments: readonly TaskAssignment[], home: { sender: MeshMember; members: MeshMember[] },
  refused: ReadonlySet<string> = new Set(),
) {
  const adults = new Map<string, MemberPart>(), minors: string[] = [];
  for (const a of assignments) {
    if (!a.taskId.startsWith("appt:")) continue;
    const m = uniqueMember(a.subjectName, home);
    if (!m || refused.has(m.userId)) continue;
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

/** A part already sent for a day: the newest first. */
export interface SentPart { to: string; status: string; message: string }

export interface DayHandoffPort extends HandoffPort {
  /** null when the read failed, so nothing is sent blind. */
  dayParts(fromUser: string, day: string): Promise<SentPart[] | null>;
}

export function supabaseDayPort(sb: SupabaseClient): DayHandoffPort {
  return {
    ...supabaseHandoffPort(sb),
    async dayParts(fromUser, day) {
      const { data, error } = await sb.from("zad_agent_handoffs").select("to_user_id,status,payload").eq("from_user_id", fromUser)
        .eq("handoff_kind", "errand").eq("payload->>day", day).order("created_at", { ascending: false }).limit(50);
      if (error) return null;
      return ((data ?? []) as Array<{ to_user_id: string; status: string; payload: { message?: string } }>)
        .map((r) => ({ to: r.to_user_id, status: r.status, message: String(r.payload?.message ?? "") }));
    },
  };
}

const partMessage = (day: string, p: MemberPart) => `خطة يوم ${day}:\n- ${p.lines.join("\n- ")}`.slice(0, RELAY_TEXT_MAX);

/** The newest part this person got for the day is this same text and still stands: don't ask again. */
const unchanged = (day: string, p: MemberPart, asked: readonly SentPart[]) => {
  const last = asked.find((r) => r.to === p.userId);
  return !!last && last.status !== "expired" && last.message.trim() === partMessage(day, p).trim();
};

/**
 * Whoever refused their part is away that whole day: busy for every free-adult suggestion. Their own appointment
 * cannot move, so the solver's change to it is dropped and the returned note says so.
 */
function withoutRefusers(day: string, built: DayBuilt, home: Home, refused: ReadonlySet<string>) {
  const times = new Map(built.times), notes: string[] = [];
  const whose = (name: string | null | undefined) => {
    const m = uniqueMember(name, home);
    return m && refused.has(m.userId) ? m : null;
  };
  const assignments = built.assignments.map((a) => {
    const t = whose(a.subjectName) && built.problem.tasks.find((x) => x.id === a.taskId);
    return t ? { ...a, action: "keep" as const, assignedStartMin: t.startMin, assignedEndMin: t.endMin } : a;
  });
  for (const m of home.members.filter((x) => refused.has(x.userId))) {
    times.set(m.userId, [...(times.get(m.userId) ?? []), { startMin: 0, endMin: 1440, reason: "rest" }]);
    const own = assignments.filter((a) => a.taskId.startsWith("appt:") && whose(a.subjectName)?.userId === m.userId)
      .map((a) => `«${a.taskTitle}» الساعة ${clock(a.assignedStartMin)}`);
    notes.push(
      `${m.alias ?? m.label} رفض جزءه ليوم ${day}: مش متاح اليوم كله ومش هيتبعتله تاني.` +
        (own.length ? ` ميعاده هو (${own.join("، ")}) مابيتنقلش.` : ""),
    );
  }
  return { assignments, times, notes };
}

type Home = { sender: MeshMember; members: MeshMember[] };
type DayBuilt = {
  family: string; problem: FamilyOrProblem; assignments: TaskAssignment[]; collisions: Parameters<typeof familyDayText>[0];
  times: ReadonlyMap<string, readonly ProtectedLifeBlock[]>;
};

/**
 * م١.٥: ميعادين للمنادي في نفس الوقت ⇒ مين الكبير الفاضي ياخد التاني. الانشغال = أوقاته المحمية (اللي متاح قراها)
 * ومهامه في الخطة. اقتراح بس، ومحتاج موافقتهم؛ القاصر عمره ما يتقترح.
 */
export function freeAdultLines(
  tasks: readonly FamilyOrTask[], me: string, home: Home, times: ReadonlyMap<string, readonly ProtectedLifeBlock[]>,
): string[] {
  const minors = new Set(home.members.filter((m) => isMinorMeshMember(m)).map((m) => m.userId));
  const isKids = (t: FamilyOrTask) => minors.has(t.participantUserIds?.[0] ?? "");
  const mine = tasks.filter((t) => t.id.startsWith("appt:") && t.participantUserIds?.length === 1 && (t.participantUserIds[0] === me || isKids(t)))
    .sort((a, b) => a.startMin - b.startMin || (a.id < b.id ? -1 : a.id > b.id ? 1 : 0));
  const adults = home.members.map((m) => ({ userId: m.userId, alias: m.alias ?? m.label ?? null, minor: isMinorMeshMember(m) }));
  const busy: Record<string, Slot[]> = {};
  for (const a of adults) {
    busy[a.userId] = [
      ...(times.get(a.userId) ?? []).map((b) => ({ startMin: b.startMin, endMin: b.endMin })),
      ...tasks.filter((t) => t.participantUserIds?.includes(a.userId)).map((t) => ({ startMin: t.startMin, endMin: t.endMin })),
    ];
  }
  const out: string[] = [], seen = new Set<string>();
  for (let i = 0; i < mine.length; i++) {
    for (let j = i + 1; j < mine.length; j++) {
      // The child's event is the one another adult can take, never the caller's own beside it.
      const [a, b] = isKids(mine[i]) && !isKids(mine[j]) ? [mine[j], mine[i]] : [mine[i], mine[j]];
      if (seen.has(b.id) || !(a.startMin < b.endMin && b.startMin < a.endMin)) continue;
      seen.add(b.id);
      const who = freeAdult({ startMin: b.startMin, endMin: b.endMin }, me, adults, busy);
      if (who?.alias) out.push(`«${b.title}» ممكن يروحه ${who.alias} (فاضي وقتها) — اقتراح بس، محتاج موافقتهم.`);
    }
  }
  return out;
}

const minutes = (t: unknown): number | null => {
  const m = /^([01]\d|2[0-3]):([0-5]\d)/.exec(String(t ?? "").trim());
  return m ? Number(m[1]) * 60 + Number(m[2]) : null;
};

/** النوم بيعدّي نص الليل: جزء في آخر اليوم وجزء في أوله. */
export function sleepBlocks(bed: unknown, wake: unknown): ProtectedLifeBlock[] {
  const b = minutes(bed), w = minutes(wake);
  if (b === null || w === null) return [];
  return b < w ? [{ startMin: b, endMin: w, reason: "rest" }] : [{ startMin: b, endMin: 1440, reason: "rest" }, { startMin: 0, endMin: w, reason: "rest" }];
}

const DOSE_MIN = 15;

/**
 * 8.3: أوقات محمية من اللي متخزن أصلاً. المنادي: نومه وجرعاته هو. الأولاد: حصصهم، للـadmin بس (نفس صلاحية الجدول).
 * بالغ تاني: نومه بس، ولو هو وافق (share_rest_times)؛ جرعاته عمرها ما تتقرا. قراية فشلت = من غير أوقات، زي الأول.
 */
async function protectedTimes(sb: SupabaseClient, userId: string, day: string, home: Home): Promise<Map<string, ProtectedLifeBlock[]>> {
  const others = home.members.filter((m) => m.userId !== userId);
  // M2.1: كل قراية لجدول حد تاني بتعدّي من بوابة العيلة (الأولاد لولي الأمر، البالغ بموافقته على أوقات الراحة).
  const scope = await loadFamilyScope(sb, userId, home.sender.familyId ?? null);
  const kids = others.filter((m) => isMinorMeshMember(m) && scope.can(m.userId, "schedule"));
  const adultIds = others.filter((m) => !isMinorMeshMember(m) && scope.can(m.userId, "schedule")).map((m) => m.userId);
  const weekday = new Date(`${day}T12:00:00Z`).getUTCDay() || 7; // ISO زي الجدول
  const [mine, shared, meds, school] = await Promise.all([
    sb.from("zad_users").select("sleep_bed,sleep_wake").eq("id", userId).maybeSingle(),
    sb.from("zad_users").select("id,sleep_bed,sleep_wake").in("id", adultIds),
    sb.from("zad_pharmacy_items").select("dose_times,for_person").eq("user_id", userId).limit(100),
    sb.from("family_school_timetable").select("member_id,starts_at,ends_at").eq("weekday", weekday).in("member_id", kids.map((m) => m.memberId)),
  ]);
  const out = new Map<string, ProtectedLifeBlock[]>();
  const add = (id: string, blocks: ProtectedLifeBlock[]) => out.set(id, [...(out.get(id) ?? []), ...blocks]);
  type Sleep = { id: string; sleep_bed?: string | null; sleep_wake?: string | null };
  const me = mine.data as Sleep | null;
  add(userId, sleepBlocks(me?.sleep_bed, me?.sleep_wake));
  for (const r of (shared.data ?? []) as Sleep[]) add(r.id, sleepBlocks(r.sleep_bed, r.sleep_wake));
  for (const r of (meds.data ?? []) as Array<{ dose_times?: string | null; for_person?: string | null }>) {
    if (r.for_person) continue;
    for (const t of String(r.dose_times ?? "").split(",").map(minutes)) {
      if (t !== null) add(userId, [{ startMin: t, endMin: Math.min(1440, t + DOSE_MIN), reason: "meds" }]);
    }
  }
  for (const r of (school.data ?? []) as Array<{ member_id: string; starts_at: string; ends_at: string }>) {
    const kid = kids.find((m) => m.memberId === r.member_id), a = minutes(r.starts_at), b = minutes(r.ends_at);
    if (kid && a !== null && b !== null) add(kid.userId, [{ startMin: a, endMin: b, reason: "study" }]);
  }
  return out;
}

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
    members: home ? [{ ...home.sender, label: home.sender.label ?? "العميل" }, ...home.members.filter((m) => m.userId !== userId)] : [],
  });
  let times = new Map<string, ProtectedLifeBlock[]>();
  // الميعاد اللي for_person بتاعه يطابق فرد واحد بالظبط بيتربط بيه، فأوقات راحته ما بتتخبطش. غير كده زي ما هو.
  if (home) {
    problem.tasks = problem.tasks.map((t) => {
      if (!t.id.startsWith("appt:")) return t;
      const m = uniqueMember(t.subjectName, home);
      // من غير اسم = ميعاد المنادي نفسه. اسم مش معروف = ولا حد، فأوقات المنادي ماتتحسبش على ميعاد غيره.
      // An adult's event is their own time, so two adults busy at once is not a clash. A child still needs the caller.
      const ownerUserId = !t.subjectName || (m && isMinorMeshMember(m)) ? userId : m?.userId ?? `person:${plain(t.subjectName)}`;
      return { ...t, ownerUserId, participantUserIds: m ? [m.userId] : t.subjectName ? [] : [userId] };
    });
    times = await protectedTimes(sb, userId, day, home).catch(() => new Map<string, ProtectedLifeBlock[]>());
    problem.members = problem.members.map((m) => {
      const protectedBlocks = times.get(m.userId) ?? [];
      return protectedBlocks.length ? { ...m, lifeProfile: { ...resolveMemberLifeProfile(m), energyWindow: { protectedBlocks } } } : m;
    });
  }
  if (problem.tasks.length === 0) return familyDayText([], [], 0);
  const solved = await solveFamilyScheduleConflictsMilp(problem); // ZAD_OR_MILP: OFF = نفس المحرك
  if (!solved.ok) return `مرفوض: ${solved.messageAr}`;
  return { family: me.family_id, problem, assignments: solved.optimalPlan.assignments, collisions: solved.collisions, times };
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
  const { problem } = built;
  const asked = home ? await port.dayParts(userId, day).catch(() => null) : [];
  const refused = new Set((asked ?? []).filter((r) => r.status === "declined").map((r) => r.to));
  const { assignments, times, notes } = home
    ? withoutRefusers(day, built, home, refused)
    : { assignments: built.assignments, times: built.times, notes: [] as string[] };

  // 9.2: بند تكلفته من حد البيت وطالع محتاج مسؤولين اتنين، فالخطة ماتتقدمش على إنها متقررة.
  const line = await twoOkAbove(sb, built.family);
  const over = assignments.filter((a) => needsTwoOk(line, a.totalCost));
  const rule = over.length ? `\n${over.map((a) => `«${a.taskTitle}» (${a.totalCost})`).join("، ")}: ${twoOkNote(line!)}` : "";

  const { parts, minors, key } = home ? memberParts(day, assignments, home, refused) : { parts: [], minors: [], key: "" };

  if (action === "plan") {
    const free = home ? freeAdultLines(problem.tasks, userId, home, times) : [];
    const text = [familyDayText(built.collisions, assignments, problem.tasks.length) + rule, ...free, ...notes].join("\n");
    if (parts.length === 0) return text;
    const same = parts.filter((p) => unchanged(day, p, asked ?? [])), toAsk = parts.filter((p) => !same.includes(p));
    const kept = same.length ? `\nجزء ${same.map((p) => p.alias).join("، ")} زي ما هو ومتبعت قبل كده: مش هيتسأل تاني.` : "";
    if (toAsk.length === 0) return text + kept;
    return `${text}${kept}\nأجزاء الأفراد: ${toAsk.map((p) => `${p.alias}: ${p.lines.join("، ")}`).join(" | ")}.` +
      ` لو العميل وافق يتبعت لكل فرد جزؤه: نادي plan_family_day بـaction=apply وplan_key=${key} وday=${day}. ماتقولش إنها اتبعتت قبل النداء.`;
  }
  if (parts.length === 0) return "مرفوض: مفيش جزء لفرد بالغ تاني من العيلة يتبعت له في الخطة دي.";
  if (String(input?.plan_key ?? "") !== key) return "مرفوض: الخطة اتغيّرت من وقت ما اتعرضت. اعرضها من جديد (action=plan) وخد موافقته عليها.";

  const sent: string[] = [], already: string[] = [], failed: string[] = [];
  const nowIso = new Date().toISOString();
  for (const p of parts) {
    try {
      if (asked === null) { failed.push(`${p.alias} (مقدرتش أتأكد إنها ماتبعتتش قبل كده)`); continue; }
      if (unchanged(day, p, asked)) { already.push(p.alias); continue; }
      const built2 = buildMemberAgentHandoff({
        sender: home!.sender, members: home!.members, targetHint: p.alias,
        message: partMessage(day, p),
        handoffKind: "errand", domain: "reminder", enableCalmMediation: false,
        extraPayload: { deliver_at: nowIso, plan_key: key, day },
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
  if (already.length) out.push(`كان متسجّل قبل كده بنفس الكلام ومااتبعتش تاني: ${already.join("، ")}.`);
  if (failed.length) out.push(`فشل التسجيل لـ: ${failed.join("، ")}. ماتقولش إنه اتبعت لهم.`);
  if (minors.length) out.push(`مااتبعتش لقاصر: ${minors.join("، ")}.`);
  return out.join("\n") + rule;
}
