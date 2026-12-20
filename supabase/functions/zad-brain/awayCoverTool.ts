// 9.5: «حد غايب أو تعبان»: مهامه المفتوحة تتوزع مؤقتاً بموافقة وترجع لوحدها (خلف ZAD_AWAY_COVER).
// الحساب في _shared/or/awayCover.ts (مايتغيرش)، والتنفيذ كله أو ولا حاجة في zad_away_cover_apply (20261233140000).
// مفيش سبب للغياب في أي تخزين أو إشعار؛ الأطفال مايستعملوش الأداة.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { DEFAULT_WEEK_MINUTES } from "../_shared/choreDistribution.ts";
import { isMinorAccount } from "../_shared/minor.ts";
import { type AwayCoverPlan, type Duty, type Helper, planAwayCover } from "../_shared/or/awayCover.ts";
import { recordAction, type AuditScope } from "./audit.ts";
import { isExplicitApproval } from "./memberGoalWiring.ts";
import type { RunContext } from "./validators.ts";

export const awayCoverEnabled = (): boolean => Deno.env.get("ZAD_AWAY_COVER") === "1";
export const AWAY_COVER_INTENT =
  /(غايب|غايبه|تعبان|تعبانه|عيان|عيانه|مريض|مريضه|مسافر|مسافره|هسافر|سافر|سافره).{0,40}(مين يشيل|يشيل|وزع|مهام|شغل)|(مين|حد) يشيل.{0,15}(شغل|مهام)|وزع\S*.{0,12}مهام[يه]|رجع\S*.{0,15}مهام/;
/** سؤال خطة التوزيع بيخلّي «اه» اللي بعده تجيب الأداة (intentToolHints(message, priorReply)). */
export const AWAY_COVER_ASKED = /التوزيع المؤقت/;

const DEFAULT_CHORE_MINUTES = 15;
const DAY_MS = 86_400_000;

interface MemberRow { id: string; family_id: string; user_id: string | null; role: string | null; alias: string | null }
interface ChoreRow { id: string; title: string | null; due_date: string | null; minutes: number | null; assigned_to: string }

const norm = (s: string): string =>
  s.replace(/[\u064B-\u065F\u0670]/g, "").replace(/[أإآ]/g, "ا").replace(/ى/g, "ي").replace(/ة/g, "ه").trim().toLowerCase();

const REASONS: Record<string, string> = {
  not_in_family: "مرفوض: مش لاقي العيلة أو الفرد ده.",
  not_allowed: "مرفوض: ده متاح لمسؤول العيلة أو للفرد نفسه، والمهام اللي عليها مكافأة لمسؤول العيلة بس.",
  bad_until: "مرفوض: تاريخ الرجوع لازم يكون بعد النهارده وفي حدود ٦٠ يوم.",
  bad_moves: "مرفوض: توزيع مش سليم (فاضي أو أكتر من ٥٠ أو متكرر).",
  stale: "مرفوض: حاجة اتغيّرت في المهام من وقت الاقتراح، اطلب الاقتراح من جديد.",
};
const refusal = (reason: unknown): string => REASONS[String(reason)] ?? "مرفوض: مقدرتش أنفّذ التوزيع.";

/** الفرد بالاسم المستعار في العيلة («أنا» = المنادي). null لو مفيش أو أكتر من واحد. */
function resolveMember(members: MemberRow[], me: MemberRow, wanted: string): MemberRow | null {
  const w = norm(wanted).replace(/^ال/, "");
  if (["انا", "me", "i", "نفسي"].includes(w)) return me;
  const alias = (m: MemberRow) => norm(m.alias ?? "").replace(/^ال/, "");
  const exact = members.filter((m) => alias(m) === w);
  if (exact.length === 1) return exact[0];
  if (exact.length > 1) return null;
  const loose = members.filter((m) => w.length >= 2 && alias(m).startsWith(w));
  return loose.length === 1 ? loose[0] : null;
}

async function buildPlan(sb: SupabaseClient, family: string, member: MemberRow, members: MemberRow[], untilIso: string, now: Date) {
  const { data: chores } = await sb.from("family_chores")
    .select("id,title,due_date,minutes,assigned_to").eq("family_id", family).eq("is_completed", false).limit(500);
  const open = (chores ?? []) as ChoreRow[];
  const { data: prefs } = await sb.from("family_chore_preferences")
    .select("member_id,minutes_per_week").eq("family_id", family).limit(100);
  const week = new Map(((prefs ?? []) as Array<{ member_id: string; minutes_per_week: number | null }>)
    .map((p) => [p.member_id, p.minutes_per_week ?? DEFAULT_WEEK_MINUTES]));
  const nowIso = now.toISOString();
  const duties: Duty[] = open.filter((c) => c.assigned_to === member.id).map((c) => {
    const due = c.due_date ? Date.parse(c.due_date) : NaN;
    return {
      id: c.id, title: c.title ?? "مهمة", kind: "chore" as const, minutes: c.minutes ?? DEFAULT_CHORE_MINUTES,
      dueIso: Number.isFinite(due) && due > now.getTime() ? new Date(due).toISOString() : nowIso,
    };
  });
  const helpers: Helper[] = members.filter((m) => m.id !== member.id).map((m) => {
    const used = open.filter((c) => c.assigned_to === m.id).reduce((s, c) => s + (c.minutes ?? DEFAULT_CHORE_MINUTES), 0);
    return {
      id: m.id, name: m.alias ?? "فرد", isMinor: m.role === "child", canDrive: false,
      freeMinutes: Math.max(0, (week.get(m.id) ?? DEFAULT_WEEK_MINUTES) - used),
    };
  });
  const plan = planAwayCover({ awayFromIso: nowIso, awayUntilIso: untilIso, duties, helpers });
  return { plan, duties, helpers };
}

function planText(who: string, until: string, plan: AwayCoverPlan, duties: Duty[], helpers: Helper[]): string {
  const title = (id: string) => duties.find((d) => d.id === id)?.title ?? "مهمة";
  const byHelper = new Map<string, string[]>();
  for (const a of plan.assignments) byHelper.set(a.helperId, [...(byHelper.get(a.helperId) ?? []), title(a.dutyId)]);
  const lines = [...byHelper].map(([h, t]) => `- ${helpers.find((x) => x.id === h)?.name ?? "فرد"}: ${t.join("، ")}`);
  const out = [`توزيع مؤقت لمهام ${who} لحد ${until}:`, ...lines];
  if (plan.uncovered.length) out.push(`مش هتتغطى (مفيش وقت عند حد): ${plan.uncovered.map((u) => title(u.dutyId)).join("، ")}`);
  out.push("اسأل العميل: أطبّق التوزيع المؤقت ده؟ ولا تطبّقه من غير موافقته الصريحة، والمهام بترجع لصاحبها لوحدها.");
  return out.join("\n");
}

export async function execAwayCover(
  sb: SupabaseClient,
  userId: string,
  input: Record<string, unknown>,
  ctx?: RunContext,
  scope?: AuditScope,
  now = new Date(),
): Promise<string> {
  if (!awayCoverEnabled()) return "مرفوض: توزيع مهام الغياب مش متاح دلوقتي.";
  const action = String(input?.action ?? "plan");
  if (!["plan", "apply", "end"].includes(action)) return "مرفوض: action لازم plan أو apply أو end.";
  const untilDay = String(input?.until ?? "").trim();
  if (action !== "end") {
    if (!/^\d{4}-\d{2}-\d{2}$/.test(untilDay) || !Number.isFinite(Date.parse(untilDay))) {
      return "مرفوض: تاريخ الرجوع (until) لازم يكون YYYY-MM-DD.";
    }
    const t = Date.parse(`${untilDay}T00:00:00Z`);
    if (t <= now.getTime() || t > now.getTime() + 60 * DAY_MS) return REASONS.bad_until;
  }

  const { data: meRaw, error: meErr } = await sb.from("family_members")
    .select("id,family_id,user_id,role,alias").eq("user_id", userId).eq("is_home", true).maybeSingle();
  const me = meRaw as MemberRow | null;
  if (meErr || !me?.family_id) return "مرفوض: مش لاقي عيلتك.";
  if (await isMinorAccount(sb, userId, me.role)) return "مرفوض: ده حساب طفل/قاصر، التوزيع لولي الأمر.";

  const { data: ms } = await sb.from("family_members").select("id,family_id,user_id,role,alias").eq("family_id", me.family_id).limit(50);
  const members = (ms ?? []) as MemberRow[];
  const target = resolveMember(members, me, String(input?.member ?? ""));
  if (!target) return "مرفوض: مش عارف أحدد الفرد، اسأل العميل يقصد مين بالاسم.";
  const who = target.id === me.id ? "حضرتك" : (target.alias ?? "الفرد");

  if (action === "end") {
    const { data, error } = await sb.rpc("zad_away_cover_end", { p_user: userId, p_member: target.id });
    if (error || !data) return "مرفوض: مقدرتش أرجّع المهام.";
    if (!data.ok) return refusal(data.reason);
    if (ctx) { ctx.mutationCount++; ctx.mutations.push({ tool: "cover_for_away", old: null, new: { ended: target.id, returned: data.returned } }); }
    if (scope) {
      await recordAction(sb, userId, scope, {
        tool: "cover_for_away", input: { action, member: target.id }, previous: null, next: { returned: data.returned },
        summary: `رجوع مهام ${who} بدري`,
      });
    }
    return `رجّعت ${data.returned} مهمة لـ${who}.`;
  }

  const untilIso = `${untilDay}T00:00:00.000Z`;
  const { plan, duties, helpers } = await buildPlan(sb, me.family_id, target, members, untilIso, now);
  if (action === "plan") {
    if (duties.length === 0) return `مفيش مهام مفتوحة على ${who} تتوزع.`;
    return planText(who, untilDay, plan, duties, helpers);
  }

  if (!isExplicitApproval(ctx?.said)) return "مرفوض: لازم موافقة العميل الصريحة في رسالته الحالية. اعرض الخطة (action=plan) واسأله الأول.";
  if (plan.assignments.length === 0) return "مرفوض: مفيش مهام تتوزع (مفيش وقت عند حد أو مفيش مهام).";
  const moves = plan.assignments.map((a) => ({ chore_id: a.dutyId, to_member: a.helperId }));
  const { data, error } = await sb.rpc("zad_away_cover_apply", { p_user: userId, p_member: target.id, p_until: untilIso, p_moves: moves });
  if (error || !data) return "مرفوض: مقدرتش أنفّذ التوزيع.";
  if (!data.ok) return refusal(data.reason);
  if (ctx) { ctx.mutationCount++; ctx.mutations.push({ tool: "cover_for_away", old: null, new: { member: target.id, moved: data.moved, until: untilDay } }); }
  if (scope) {
    await recordAction(sb, userId, scope, {
      tool: "cover_for_away", input: { action, member: target.id, until: untilDay }, previous: null, next: { moves },
      summary: `توزيع مؤقت لمهام ${who} لحد ${untilDay}`,
    });
  }
  const left = plan.uncovered.length ? ` وفضلت ${plan.uncovered.length} من غير تغطية.` : "";
  return `اتوزعت ${data.moved} مهمة مؤقتاً لحد ${untilDay} وهترجع لصاحبها لوحدها.${left}`;
}
