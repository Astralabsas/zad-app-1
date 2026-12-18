// 4.22: «زاد واعي مش منبّه». سطر واحد هادي لكل عميل: أهم حاجة طالعة من إشارات موجودة (تعارض مواعيد ٤٨ ساعة، دوا قرّب يخلص، التزام أو اشتراك قرّب يستحق، وإشارات العيلة المشتركة بموافقة).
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
import { isMinorAccount } from "../_shared/minor.ts";
import { nextRenewal } from "../_shared/nextRenewal.ts";
import { canSee, type Person } from "../_shared/or/visibilityMatrix.ts";
import { type DriverStaffRow, findActiveDrivers } from "./driverTrips.ts";
import {
  askUnsureEnabled,
  formulateSingleClarifyingQuestion,
  type MemoryNoteRow,
  unsureToAwareCandidate,
} from "./askWhenUnsure.ts";
import {
  applyDecisionCard,
  buildClashImpactAlternatives,
  loadCityContextCandidate,
} from "./decisionWiring.ts";
import {
  extractBalanceSnapshotFromState,
  unexplainedReplanCandidate,
  unexplainedReplanEnabled,
} from "./unexplainedReplan.ts";

export const awareEnabled = (get: (k: string) => string | undefined = (k) => Deno.env.get(k)): boolean => get("ZAD_AWARE") === "1";

const DAY = 86_400_000;
const CAP = 6;
const GENERIC_ALIAS = new Set(["", "رب الأسرة", "فرد من العيلة"]);
const PRIVATE_APPT_KIND = /doctor|clinic|health|dental|lab|medical|hospital|private/i;
const nf = (n: number) => String(n).replace(/\d/g, (d) => "٠١٢٣٤٥٦٧٨٩"[Number(d)]);

type Appt = Parameters<typeof eventsFromRows>[0];
type Dose = Parameters<typeof eventsFromRows>[1];
export type Med = {
  id: string;
  name: string;
  remaining_quantity: number | null;
  daily_dose_count: number | null;
  units_per_dose: number | null;
  owner_alias?: string | null;
  is_recurring?: boolean | null;
};

export type FamilyMemberRow = {
  id?: string | null;
  user_id: string | null;
  role: string | null;
  alias: string | null;
  family_id?: string | null;
  member_kind?: string | null;
  birth_year?: number | null;
};

export type FamilyShareRow = {
  owner_id: string | null;
  scope: string | null;
  status: string | null;
};

export type FamilyMedRow = Med & {
  user_id: string;
  is_private?: boolean | null;
};

export type FamilyApptRow = {
  id: string;
  user_id?: string | null;
  title: string;
  starts_at: string;
  kind?: string | null;
  for_person?: string | null;
};

export type ObligationRow = {
  id: string;
  title: string;
  amount: number | null;
  kind?: string | null;
  due_day?: number | null;
  due_date?: string | null;
  recurrence?: string | null;
  active?: boolean | null;
};

export type SubscriptionRow = {
  id: string;
  title: string;
  amount: number | null;
  renewal_date?: string | null;
  due_day?: number | null;
  billing_cycle?: string | null;
  is_active?: boolean | null;
};

export function isPrivateAppointmentKind(kind: string | null | undefined): boolean {
  return PRIVATE_APPT_KIND.test(String(kind ?? ""));
}

/** مواعيد العيلة المتاحة: مواعيد الشخص نفسه + مواعيد الأفراد الموافقين (غير طبية/غير خاصة) موسومة باسم الفرد عند غياب for_person. */
export function buildFamilyAppointments(
  ownAppts: readonly FamilyApptRow[],
  memberAppts: readonly FamilyApptRow[],
  memberAliases: ReadonlyMap<string, string>,
): Appt {
  const out: Appt = ownAppts.map((a) => ({
    id: a.id,
    title: a.title,
    starts_at: a.starts_at,
    kind: a.kind ?? null,
    for_person: a.for_person ?? null,
  }));
  for (const a of memberAppts) {
    if (isPrivateAppointmentKind(a.kind)) continue;
    const ownerAlias = a.user_id ? (memberAliases.get(a.user_id) ?? "").trim() : "";
    const person = (a.for_person ?? "").trim() || ownerAlias || null;
    out.push({
      id: a.id,
      title: a.title,
      starts_at: a.starts_at,
      kind: a.kind ?? null,
      for_person: person,
    });
  }
  return out;
}

/** أدوية أفراد العيلة بموافقة صريحة (scope='medicines', status='granted') مع احترام قواعد القاصر والخصوصية. */
export function filterConsentingFamilyMeds(input: {
  viewerId: string;
  viewerMinor: boolean;
  familyId: string | null;
  members: readonly FamilyMemberRow[];
  shares: readonly FamilyShareRow[];
  childUserIds: ReadonlySet<string>;
  rawMeds: readonly FamilyMedRow[];
  aliases: ReadonlyMap<string, string>;
}): Med[] {
  if (input.viewerMinor || !input.familyId) return [];
  const viewerMember = input.members.find((m) => m.user_id === input.viewerId);
  const viewerRole = (viewerMember?.role ?? "").toLowerCase();
  const me: Person = {
    id: input.viewerId,
    minor: false,
    guardian: viewerRole === "admin" || viewerRole === "head" || viewerRole === "owner" || viewerRole === "parent",
    familyId: input.familyId,
  };
  const grantedOwners = new Set(
    input.shares
      .filter((s) => s.scope === "medicines" && s.status === "granted" && s.owner_id && s.owner_id !== input.viewerId)
      .map((s) => s.owner_id as string),
  );
  const out: Med[] = [];
  for (const r of input.rawMeds) {
    if (!r.user_id || r.user_id === input.viewerId) continue;
    if (!grantedOwners.has(r.user_id)) continue;
    if (r.is_private === true) continue;
    const ownerMember = input.members.find((m) => m.user_id === r.user_id);
    if (!ownerMember) continue;
    const subject: Person & { medicinePrivate?: boolean } = {
      id: r.user_id,
      minor: ownerMember.role === "child" || input.childUserIds.has(r.user_id),
      guardian: ownerMember.role === "admin",
      familyId: input.familyId,
      medicinePrivate: false,
    };
    if (!canSee(me, subject, "medicines", { medicines: true })) continue;
    const alias = (input.aliases.get(r.user_id) ?? ownerMember.alias ?? "").trim();
    out.push({
      id: r.id,
      name: r.name,
      remaining_quantity: r.remaining_quantity,
      daily_dose_count: r.daily_dose_count,
      units_per_dose: r.units_per_dose,
      is_recurring: r.is_recurring ?? null,
      owner_alias: alias && !GENERIC_ALIAS.has(alias) ? alias : null,
    });
  }
  return out;
}

function localIsoDate(now: Date, tz: string): string {
  try {
    const s = new Intl.DateTimeFormat("en-CA", { timeZone: tz, year: "numeric", month: "2-digit", day: "2-digit" }).format(now);
    if (/^\d{4}-\d{2}-\d{2}$/.test(s)) return s;
  } catch { /* fall back to UTC */ }
  return now.toISOString().slice(0, 10);
}

function nextQuarterlyDate(dueDate: string | null | undefined, dueDay: number | null | undefined, asOf: string): string | null {
  const anchorStr = dueDate ? String(dueDate).slice(0, 10) : null;
  let cur: Date | null = null;
  if (anchorStr && /^\d{4}-\d{2}-\d{2}$/.test(anchorStr)) {
    const d = new Date(`${anchorStr}T00:00:00Z`);
    if (Number.isFinite(d.getTime()) && d.toISOString().slice(0, 10) === anchorStr) cur = d;
  }
  const asof = new Date(`${asOf}T00:00:00Z`);
  if (!Number.isFinite(asof.getTime())) return null;
  if (!cur) {
    const day = Number(dueDay);
    if (!Number.isInteger(day) || day < 1 || day > 31) return null;
    const y = asof.getUTCFullYear(), m = asof.getUTCMonth();
    const last = new Date(Date.UTC(y, m + 1, 0)).getUTCDate();
    cur = new Date(Date.UTC(y, m, Math.min(day, last)));
  }
  const anchorDay = cur.getUTCDate();
  for (let i = 0; cur < asof && i < 200; i++) {
    const baseYear: number = cur.getUTCFullYear();
    const baseMonth: number = cur.getUTCMonth() + 3;
    const nextYear: number = baseYear + Math.floor(baseMonth / 12);
    const nextMonth: number = baseMonth % 12;
    const last = new Date(Date.UTC(nextYear, nextMonth + 1, 0)).getUTCDate();
    cur = new Date(Date.UTC(nextYear, nextMonth, Math.min(anchorDay, last)));
  }
  return cur < asof ? null : cur.toISOString().slice(0, 10);
}

function nextObligationDue(o: ObligationRow, today: string): string | null {
  const rec = String(o.recurrence ?? "monthly").trim().toLowerCase();
  if (rec === "once") {
    const d = o.due_date ? String(o.due_date).slice(0, 10) : null;
    return d && /^\d{4}-\d{2}-\d{2}$/.test(d) && d >= today ? d : null;
  }
  if (rec === "quarterly") return nextQuarterlyDate(o.due_date, o.due_day, today);
  const cycle = rec === "yearly" || rec === "annual" ? "YEARLY" : rec === "weekly" ? "WEEKLY" : "MONTHLY";
  return nextRenewal(o.due_date, o.due_day, cycle, today);
}

/** الالتزامات والاشتراكات النشطة المستحقة خلال ٣ أيام بتدخل المنافسة في awarePick. */
export function commitmentCandidates(
  obligations: readonly ObligationRow[],
  subscriptions: readonly SubscriptionRow[],
  now: Date,
  tz = "UTC",
): Candidate[] {
  const today = localIsoDate(now, tz);
  const todayMs = Date.parse(`${today}T00:00:00Z`);
  if (!Number.isFinite(todayMs)) return [];
  const out: Candidate[] = [];
  const whenLabel = (days: number) => days === 0 ? "النهارده" : days === 1 ? "بكرة" : `بعد ${nf(days)} أيام`;

  for (const o of obligations) {
    if (o.active === false) continue;
    const title = String(o.title ?? "").trim();
    if (!title) continue;
    const due = nextObligationDue(o, today);
    if (!due) continue;
    const days = Math.round((Date.parse(`${due}T00:00:00Z`) - todayMs) / DAY);
    if (days < 0 || days > 3) continue;
    const amt = Number(o.amount) > 0 ? ` (${nf(Math.round(Number(o.amount)))})` : "";
    out.push({
      key: `money:due:obl:${o.id}:${due}`.slice(0, 55),
      kind: "money",
      text: `التزام «${title}»${amt} مستحق ${whenLabel(days)}.`,
      value: 0.72,
      urgency: days <= 1 ? 0.8 : 0.6,
      confidence: 0.85,
      reasons: ["التزام متكرر مستحق خلال ٣ أيام"],
      alternatives: ["تجهيز المبلغ قبل الاستحقاق"],
    });
  }

  for (const s of subscriptions) {
    if (s.is_active === false) continue;
    const title = String(s.title ?? "").trim();
    if (!title) continue;
    const cycle = String(s.billing_cycle ?? "MONTHLY").trim().toUpperCase();
    let due: string | null;
    if (cycle === "ONE_TIME") {
      const d = s.renewal_date ? String(s.renewal_date).slice(0, 10) : null;
      due = d && /^\d{4}-\d{2}-\d{2}$/.test(d) && d >= today ? d : null;
    } else {
      due = nextRenewal(s.renewal_date, s.due_day, cycle, today);
    }
    if (!due) continue;
    const days = Math.round((Date.parse(`${due}T00:00:00Z`) - todayMs) / DAY);
    if (days < 0 || days > 3) continue;
    const amt = Number(s.amount) > 0 ? ` (${nf(Math.round(Number(s.amount)))})` : "";
    out.push({
      key: `money:due:sub:${s.id}:${due}`.slice(0, 55),
      kind: "money",
      text: `اشتراك «${title}»${amt} هيتجدد ${whenLabel(days)}.`,
      value: 0.68,
      urgency: days <= 1 ? 0.75 : 0.55,
      confidence: 0.85,
      reasons: ["اشتراك نشط هيتجدد خلال ٣ أيام"],
      alternatives: ["مراجعة الاشتراك أو تجهيز الرصيد"],
    });
  }

  return out;
}

export interface ClashWindow {
  conflictedUserId?: string | null;
  start: string;
  end: string;
}

export interface BackupMember {
  id: string;
  userId?: string | null;
  user_id?: string | null;
  alias: string | null;
  role?: string | null;
  member_kind?: string | null;
  birth_year?: number | null;
}

export interface BackupAppt {
  user_id?: string | null;
  for_person?: string | null;
  starts_at: string;
  end_at?: string | null;
  status?: string | null;
}

export interface BackupContext {
  viewerId: string;
  viewerAliases?: readonly string[];
  members: readonly BackupMember[];
  appointments: readonly BackupAppt[];
  choreCounts: ReadonlyMap<string, number> | Record<string, number>;
  careResponsibleIds: ReadonlySet<string> | readonly string[];
  driverAvailable?: boolean;
  driverLabel?: string | null;
}

export function driverDispatchPrompt(driverLabel?: string | null): string {
  const label = (driverLabel ?? "").trim();
  return label
    ? `السائق (${label}) متاح — تحب أبعت له مشوار التوصيل؟`
    : "السائق متاح — تحب أبعت له مشوار التوصيل؟";
}

/**
 * اختيار فرد بالغ فاضي من العيلة كبديل مقترح عند تعارض ميعاد مع ميعاد طبي لتابع (اقتراح بس، من غير تنفيذ أو إرسال قبل الموافقة).
 * الترتيب: المسؤول المقبول في zad_relative_care أولاً، ثم الأعلى في إنجاز مهام العيلة.
 */
export function pickBackupMember(
  clashWindow: ClashWindow,
  members: readonly BackupMember[],
  appointments: readonly BackupAppt[],
  choreCounts: ReadonlyMap<string, number> | Record<string, number>,
  careResponsibleIds: ReadonlySet<string> | readonly string[],
  nowYear = new Date().getUTCFullYear(),
): { memberId: string; userId: string | null; name: string; prompt: string } | null {
  const winStart = Date.parse(clashWindow.start);
  const winEnd = Date.parse(clashWindow.end);
  if (!Number.isFinite(winStart) || !Number.isFinite(winEnd) || winEnd <= winStart) return null;

  const careSet = careResponsibleIds instanceof Set ? careResponsibleIds : new Set(careResponsibleIds);
  const countsMap = choreCounts instanceof Map ? choreCounts : new Map<string, number>(Object.entries(choreCounts));
  const countOf = (m: BackupMember, uid: string | null): number =>
    Math.max(countsMap.get(m.id) ?? 0, uid ? (countsMap.get(uid) ?? 0) : 0);

  const ranked: Array<{ memberId: string; userId: string | null; name: string; care: number; chores: number }> = [];
  for (const m of members) {
    const uid = m.userId ?? m.user_id ?? null;
    if (clashWindow.conflictedUserId && (uid === clashWindow.conflictedUserId || m.id === clashWindow.conflictedUserId)) {
      continue;
    }
    const name = (m.alias ?? "").trim();
    if (!name || GENERIC_ALIAS.has(name)) continue;
    const role = (m.role ?? "").toLowerCase();
    const mk = (m.member_kind ?? "").toLowerCase();
    if (role === "child" || mk === "child" || mk === "teen") continue;
    if (m.birth_year != null && nowYear - m.birth_year < 18) continue;

    const busy = appointments.some((a) => {
      if (a.status && a.status !== "upcoming") return false;
      const belongs = (uid && a.user_id === uid) || (a.for_person ?? "").trim().toLowerCase() === name.toLowerCase();
      if (!belongs) return false;
      const aStart = Date.parse(a.starts_at);
      if (!Number.isFinite(aStart)) return false;
      const aEnd = a.end_at && Number.isFinite(Date.parse(a.end_at)) ? Date.parse(a.end_at) : aStart + 60 * 60_000;
      return Math.max(winStart, aStart) < Math.min(winEnd, aEnd);
    });
    if (busy) continue;

    const isCare = (uid ? careSet.has(uid) : false) || careSet.has(m.id) ? 1 : 0;
    ranked.push({ memberId: m.id, userId: uid, name, care: isCare, chores: countOf(m, uid) });
  }

  if (ranked.length === 0) return null;
  ranked.sort((a, b) => {
    if (b.care !== a.care) return b.care - a.care;
    if (b.chores !== a.chores) return b.chores - a.chores;
    return a.memberId < b.memberId ? -1 : a.memberId > b.memberId ? 1 : 0;
  });
  const top = ranked[0];
  return {
    memberId: top.memberId,
    userId: top.userId,
    name: top.name,
    prompt: `${top.name} فاضي وقتها ودايماً بيساعد — تحب أبلغه؟`,
  };
}

export function buildCandidates(
  appts: Appt,
  doses: Dose,
  meds: Med[],
  now: Date,
  care: { title: string; body: string } | null = null,
  money: Candidate[] = [],
  backupContext: BackupContext | null = null,
  budgetLeft: number | null = null,
): Candidate[] {
  const out: Candidate[] = [...money];
  // 2.10: متابعة الحالة المزمنة للشخص نفسه (نص careNudge «اسأل دكتورك»، من غير رقم ولا تشخيص). pushToDevice بيمرّره على guardHealthInference/guardGlucose.
  if (care) out.push({ key: `health:care:${now.toISOString().slice(0, 10)}`, kind: "health", text: care.body, value: 0.7, urgency: 0.5, confidence: 0.8, reasons: ["متابعة دورية مستحقة"], alternatives: [] });
  const horizon = now.getTime() + 2 * DAY;
  const events = eventsFromRows(appts, doses).filter((e) => Date.parse(e.start) <= horizon);
  const plan = priorityPlan(events);
  if (plan.clashes.length) {
    const alts = plan.move.map((m) => m.reason);
    if (backupContext) {
      const hasDriver = Boolean(backupContext.driverAvailable || (backupContext.driverLabel ?? "").trim());
      const driverPrompt = hasDriver ? driverDispatchPrompt(backupContext.driverLabel) : null;
      let addedBackup = false;
      const evById = new Map(events.map((e) => [e.id, e]));
      const selfNames = new Set(["", "انا", "أنا", ...(backupContext.viewerAliases ?? []).map((s) => s.trim().toLowerCase())]);
      for (const [idA, idB] of plan.clashes) {
        const ea = evById.get(idA), eb = evById.get(idB);
        if (!ea || !eb) continue;
        const isDepMed = (e: typeof ea) => e.kind === "health" && !selfNames.has(e.person.trim().toLowerCase());
        const isErrand = (e: typeof ea) => e.kind === "other" || e.kind === "home" || e.kind === "food";
        if ((isDepMed(ea) && isErrand(eb)) || (isDepMed(eb) && isErrand(ea))) {
          const s = Math.max(Date.parse(ea.start), Date.parse(eb.start));
          const e = Math.min(Date.parse(ea.end), Date.parse(eb.end));
          if (Number.isFinite(s) && Number.isFinite(e) && e > s) {
            const backup = pickBackupMember(
              { conflictedUserId: backupContext.viewerId, start: new Date(s).toISOString(), end: new Date(e).toISOString() },
              backupContext.members,
              backupContext.appointments,
              backupContext.choreCounts,
              backupContext.careResponsibleIds,
              now.getUTCFullYear(),
            );
            if (backup && !alts.includes(backup.prompt)) {
              alts.unshift(backup.prompt);
              addedBackup = true;
            }
            if (driverPrompt && !alts.includes(driverPrompt)) {
              alts.splice(addedBackup ? 1 : 0, 0, driverPrompt);
            }
            if (addedBackup || driverPrompt) break;
          }
        }
      }
      if (driverPrompt && !alts.includes(driverPrompt)) {
        alts.push(driverPrompt);
      }
    }
    const finalAlts = buildClashImpactAlternatives({
      events,
      plan,
      budgetLeft,
      existingAlternatives: alts,
    });
    out.push({
      key: `schedule:clash:${plan.clashes.map((c) => c.join("+")).join(",")}`.slice(0, 55), kind: "schedule", text: plan.summary,
      value: 0.8, urgency: 0.8, confidence: 0.9, reasons: ["مواعيد متداخلة في آخر ٤٨ ساعة"],
      alternatives: finalAlts,
    });
  }
  for (const m of meds) {
    if (m.is_recurring === false) continue;
    const perDay = (m.daily_dose_count ?? 0) * (m.units_per_dose ?? 1);
    if (!m.name || m.remaining_quantity == null || perDay <= 0) continue;
    const days = Math.floor(m.remaining_quantity / perDay);
    if (days > 3) continue;
    const alias = (m.owner_alias ?? "").trim();
    const label = alias ? `${m.name} (${alias})` : m.name;
    const text = days <= 0
      ? `${label} خلص أو على وشك.`
      : days === 1
      ? `${label} باقي منه يوم.`
      : `${label} باقي منه حوالي ${nf(days)} ${days <= 2 ? "يوم" : "أيام"}.`;
    out.push({
      key: `health:low_med:${m.id}`.slice(0, 55), kind: "health",
      text,
      value: 0.7, urgency: days <= 1 ? 0.9 : 0.6, confidence: 0.8,
      reasons: [alias ? `الكمية المتبقية لدوا ${alias} مقسومة على الجرعة اليومية` : "الكمية المتبقية مقسومة على الجرعة اليومية"],
      alternatives: ["تجديد من الصيدلية"],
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

/** 4.29: القبض نزل قريب → نبدأ شهر جديد؟ الأداة `start_new_budget_cycle` موجودة الآن لفتح الدورة الجديدة وتحديد رصيد البداية عبر الباب الوحيد عند تأكيد العميل. */
export function paydayCandidate(txns: Txn[], cycleDay: number | null, anchoredAt: string | null, now: Date): Candidate[] {
  const inc = incomesOf(txns).map((x) => ({ amount: Number(x.amount), created_at: x.created_at }));
  const h = paydayHint(inc, cycleDay, anchoredAt, now);
  return h ? [{ key: `payday:${h.at.slice(0, 10)}`, kind: "money", text: `القبض نزل (${nf(h.amount)}). نبدأ شهر جديد ونرتّب الخطط عليه؟`, value: 0.8, urgency: 0.7, confidence: 0.85, reasons: ["دخل كبير نزل في آخر ٣ أيام"], alternatives: ["ابدأ دورة الميزانية الجديدة وحدد رصيد البداية مع زاد"] }] : [];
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
  if (!p) return null;
  const res = applyDecisionCard(p);
  return { key: res.key, text: res.text };
}

export function hourIn(tz: string, now: Date): number {
  return Number(new Intl.DateTimeFormat("en-GB", { timeZone: tz, hour: "2-digit", hour12: false }).format(now)) % 24;
}

export type AwarePush = (userId: string, title: string, body: string) => Promise<string>;

async function loadFamilySignals(
  sb: SupabaseClient,
  uid: string,
  viewerMinor: boolean,
  from: string,
  to: string,
): Promise<{
  familyMeds: Med[];
  memberAppts: FamilyApptRow[];
  aliases: Map<string, string>;
  backupMembers: BackupMember[];
  choreCounts: Map<string, number>;
  careResponsibleIds: Set<string>;
  activeDrivers: DriverStaffRow[];
}> {
  const aliases = new Map<string, string>();
  if (viewerMinor) {
    return { familyMeds: [], memberAppts: [], aliases, backupMembers: [], choreCounts: new Map(), careResponsibleIds: new Set(), activeDrivers: [] };
  }

  const { data: myFamRows } = await sb.from("family_members")
    .select("family_id,role,is_home")
    .eq("user_id", uid)
    .order("is_home", { ascending: false })
    .order("id", { ascending: true })
    .limit(1);
  const myFam = ((myFamRows ?? []) as Array<{ family_id?: string | null; role?: string | null }>)[0];
  const familyId = myFam?.family_id ?? null;
  if (!familyId) {
    return { familyMeds: [], memberAppts: [], aliases, backupMembers: [], choreCounts: new Map(), careResponsibleIds: new Set(), activeDrivers: [] };
  }

  const [membersRes, sharesRes, myHouseholdRes, careRes, choresRes] = await Promise.all([
    sb.from("family_members").select("id,user_id,role,alias,member_kind,birth_year").eq("family_id", familyId).limit(30),
    sb.from("zad_family_shares").select("owner_id,scope,status").eq("viewer_id", uid).eq("family_id", familyId).eq("status", "granted").limit(50),
    sb.from("zad_household_members").select("linked_user_id,display_name,kind").eq("user_id", uid).is("archived_at", null).limit(30),
    sb.from("zad_relative_care").select("responsible_id").eq("owner_id", uid).eq("status", "accepted").limit(50),
    sb.from("family_chores").select("assigned_to").eq("family_id", familyId).eq("is_completed", true).limit(200),
  ]);
  const members = (membersRes.data ?? []) as FamilyMemberRow[];
  const shares = (sharesRes.data ?? []) as FamilyShareRow[];
  const household = (myHouseholdRes.data ?? []) as Array<{ linked_user_id?: string | null; display_name?: string | null; kind?: string | null }>;
  const careResponsibleIds = new Set<string>(
    ((careRes as { data?: Array<{ responsible_id?: string | null }> | null })?.data ?? [])
      .map((r) => r.responsible_id ?? "").filter(Boolean),
  );
  const choreCounts = new Map<string, number>();
  for (const c of ((choresRes as { data?: Array<{ assigned_to?: string | null }> | null })?.data ?? [])) {
    if (!c.assigned_to) continue;
    choreCounts.set(c.assigned_to, (choreCounts.get(c.assigned_to) ?? 0) + 1);
  }

  for (const m of members) {
    if (!m.user_id) continue;
    const a = (m.alias ?? "").trim();
    if (a && !GENERIC_ALIAS.has(a)) aliases.set(m.user_id, a);
  }
  for (const h of household) {
    if (!h.linked_user_id) continue;
    const name = (h.display_name ?? "").trim();
    if (name && !GENERIC_ALIAS.has(name)) aliases.set(h.linked_user_id, name);
  }

  const memberIds = [...new Set(members.map((m) => m.user_id).filter((id): id is string => !!id))];
  const childRes = memberIds.length
    ? await sb.from("zad_household_members").select("linked_user_id").eq("kind", "child").is("archived_at", null).in("linked_user_id", memberIds)
    : { data: [], error: null };
  const childUserIds = new Set<string>(
    ((childRes.data ?? []) as Array<{ linked_user_id?: string | null }>).map((r) => r.linked_user_id ?? "").filter(Boolean),
  );

  const meRole = String(myFam.role ?? "").toLowerCase();
  const meIsGuardian = meRole === "admin" || meRole === "head" || meRole === "owner" || meRole === "parent";

  const grantedAny = new Set(
    shares.filter((s) => s.status === "granted" && s.owner_id && s.owner_id !== uid).map((s) => s.owner_id as string),
  );
  const medOwners = childRes.error
    ? []
    : [...new Set(
      shares
        .filter((s) => s.scope === "medicines" && s.status === "granted" && s.owner_id && s.owner_id !== uid)
        .map((s) => s.owner_id as string)
        .filter((id) => members.some((m) => m.user_id === id)),
    )];
  const apptOwners = memberIds.filter((id) => {
    if (id === uid) return false;
    if (grantedAny.has(id)) return true;
    const m = members.find((x) => x.user_id === id);
    return meIsGuardian && (m?.role === "child" || childUserIds.has(id));
  });

  const [famMedsRes, famApptsRes] = await Promise.all([
    medOwners.length
      ? sb.from("zad_pharmacy_items")
        .select("id,user_id,name,remaining_quantity,daily_dose_count,units_per_dose,is_private,is_recurring")
        .in("user_id", medOwners)
        .limit(200)
      : Promise.resolve({ data: [] }),
    apptOwners.length
      ? sb.from("zad_appointments")
        .select("id,user_id,title,starts_at,kind,for_person")
        .in("user_id", apptOwners)
        .eq("status", "upcoming")
        .gte("starts_at", from)
        .lte("starts_at", to)
        .limit(100)
      : Promise.resolve({ data: [] }),
  ]);

  const familyMeds = childRes.error
    ? []
    : filterConsentingFamilyMeds({
      viewerId: uid,
      viewerMinor,
      familyId,
      members,
      shares,
      childUserIds,
      rawMeds: (famMedsRes.data ?? []) as FamilyMedRow[],
      aliases,
    });
  const memberAppts = (famApptsRes.data ?? []) as FamilyApptRow[];
  const backupMembers: BackupMember[] = members
    .filter((m): m is FamilyMemberRow & { id: string } => typeof m.id === "string" && m.id !== "")
    .map((m) => ({
      id: m.id,
      user_id: m.user_id,
      alias: (m.user_id ? aliases.get(m.user_id) : undefined) ?? m.alias,
      role: m.role,
      member_kind: m.member_kind ?? null,
      birth_year: m.birth_year ?? null,
    }));
  const activeDrivers = meIsGuardian
    ? await findActiveDrivers(sb, familyId).catch(() => [] as DriverStaffRow[])
    : [];
  return { familyMeds, memberAppts, aliases, backupMembers, choreCounts, careResponsibleIds, activeDrivers };
}

export async function runAware(sb: SupabaseClient, push: AwarePush, now: Date = new Date()) {
  const { data: act } = await sb.rpc("zad_active_user_ids", { p_days: 7 });
  const ids = ((act ?? []) as Array<string | { zad_active_user_ids?: string }>).map((r) => typeof r === "string" ? r : String(r?.zad_active_user_ids ?? "")).filter(Boolean);
  const from = now.toISOString(), to = new Date(now.getTime() + 2 * DAY).toISOString();
  let sent = 0, skipped = 0;
  for (const uid of ids) {
    try {
      const [{ data: u }, { data: sends }, a, d, m, viewerMinor] = await Promise.all([
        sb.from("zad_users").select("country,timezone,sleep_bed,sleep_wake,cycle_start_day,balance_anchored_at,travel_country,travel_since").eq("id", uid).maybeSingle(),
        sb.from("zad_attention_sends").select("channel,sent_at,critical,held").eq("user_id", uid).gte("sent_at", new Date(now.getTime() - 7 * DAY).toISOString()).limit(500),
        sb.from("zad_appointments").select("id,title,starts_at,kind,for_person").eq("user_id", uid).eq("status", "upcoming").gte("starts_at", from).lte("starts_at", to).limit(50),
        sb.from("zad_pharmacy_doses").select("id,scheduled_at,status").eq("user_id", uid).gte("scheduled_at", from).lte("scheduled_at", to).limit(100),
        sb.from("zad_pharmacy_items").select("id,name,remaining_quantity,daily_dose_count,units_per_dose,is_recurring").eq("user_id", uid).limit(100),
        isMinorAccount(sb, uid),
      ]);
      const row = u as { country?: string | null; timezone?: string | null; sleep_bed?: string | null; sleep_wake?: string | null; cycle_start_day?: number | null; balance_anchored_at?: string | null; travel_country?: string | null; travel_since?: string | null } | null;
      let tz = row?.timezone || "";
      if (!tz) tz = String((await sb.rpc("zad_market_timezone", { p_country: row?.country ?? null })).data ?? "") || "Africa/Cairo";

      const famSignals = await loadFamilySignals(sb, uid, viewerMinor, from, to).catch((e) => {
        console.error("[aware] family signals failed:", (e as Error).message);
        return {
          familyMeds: [] as Med[],
          memberAppts: [] as FamilyApptRow[],
          aliases: new Map<string, string>(),
          backupMembers: [] as BackupMember[],
          choreCounts: new Map<string, number>(),
          careResponsibleIds: new Set<string>(),
          activeDrivers: [] as DriverStaffRow[],
        };
      });

      let care: { title: string; body: string } | null = null;
      if (careEnabled() && !viewerMinor) {
        const raw = await loadCareRaw(sb, uid);
        if (raw) care = careNudge(dueChecks(raw.conditions, raw.rows, now.toISOString().slice(0, 10)));
      }
      const said0 = ((sends ?? []) as { channel: string }[]).filter((r) => r.channel.startsWith("aware:")).map((r) => r.channel.slice(6));
      let money: Candidate[] = [];
      let budgetLeft: number | null = null;
      if (!viewerMinor) {
        try {
          const [{ data: tx }, { data: obls }, { data: subs }] = await Promise.all([
            sb.from("zad_transactions").select("amount,is_expense,category,created_at,counts_toward_budget,transfer_to,merchant_name,title").eq("user_id", uid)
              .gte("created_at", new Date(now.getTime() - 60 * DAY).toISOString()).limit(2000),
            sb.from("zad_obligations").select("id,title,amount,kind,due_day,due_date,recurrence,active").eq("user_id", uid).eq("active", true).limit(100),
            sb.from("zad_subscriptions").select("id,title,amount,renewal_date,due_day,billing_cycle,is_active").eq("user_id", uid).eq("is_active", true).limit(100),
          ]);
          const txns = (tx ?? []) as Txn[];
          money = doubtCandidate(moneyOddities(txns, now), said0.filter((k) => k.startsWith("doubt:")).map((k) => k.slice(6)));
          money.push(...commitmentCandidates((obls ?? []) as ObligationRow[], (subs ?? []) as SubscriptionRow[], now, tz));
          const { data: st } = await sb.rpc("zad_budget_state", { p_user: uid, p_tz: row?.timezone || "UTC" });
          let payDate: string | null = null;
          try {
            const pay = paydayCandidate(txns, row?.cycle_start_day ?? null, (st as { balance_anchored_at?: string | null } | null)?.balance_anchored_at ?? row?.balance_anchored_at ?? null, now);
            payDate = pay.length ? pay[0].key.slice(7) : null;
            money.push(...pay, ...gapCandidate(txns, payDate, now));
          } catch (e) { console.error("[aware] payday failed:", (e as Error).message); }
          // remaining = null لو اليوزر ماحطّش رصيد بداية، فالتوقع بيتشال بدل ما يتحسب من صفر.
          const rem = (st as { remaining?: number | null } | null)?.remaining;
          if (rem != null) {
            budgetLeft = Number(rem);
            money.push(...moneyForesight(txns, budgetLeft, now));
          }
          // 4.23 (ZAD_ASK_UNSURE === "1"): سؤال توضيحي واحد فقط للفرق غير المفسّر، متكررش ٧ أيام، ومتسجّلش في الذاكرة قبل كده.
          let loadedMemRows: MemoryNoteRow[] | null = null;
          if (askUnsureEnabled()) {
            const { data: memRows } = await sb.from("zad_memory").select("scope,note").eq("user_id", uid).is("superseded_by", null).limit(200);
            loadedMemRows = (memRows ?? []) as MemoryNoteRow[];
            const q = formulateSingleClarifyingQuestion({
              txns,
              recentAsks: (sends ?? []) as Array<{ channel: string; sent_at: string }>,
              memories: loadedMemRows,
              now,
            });
            if (q) money.push(unsureToAwareCandidate(q));
          }
          // 4.18 (ZAD_UNEXPLAINED_REPLAN === "1"): كشف فرق الرصيد/الصرف غير المفسّر ← سؤال واحد + إشارة إعادة تخطيط بدون كتابة مالية تلقائية.
          if (unexplainedReplanEnabled()) {
            if (loadedMemRows === null) {
              const { data: memRows } = await sb.from("zad_memory").select("scope,note").eq("user_id", uid).is("superseded_by", null).limit(200);
              loadedMemRows = (memRows ?? []) as MemoryNoteRow[];
            }
            const replanCand = unexplainedReplanCandidate({
              balance: extractBalanceSnapshotFromState(st, txns),
              txns,
              paydayDate: payDate,
              currentRemainingBudget: budgetLeft,
              recentAsks: (sends ?? []) as Array<{ channel: string; sent_at: string }>,
              memories: loadedMemRows,
              now,
            });
            if (replanCand) money.push(replanCand);
          }
          // 4.19 (ZAD_CITY_CONTEXT === "1"): انتقال مدينة أو سفر جديد بدون إحداثيات.
          const cityCand = await loadCityContextCandidate(
            sb,
            uid,
            (sends ?? []) as Array<{ channel: string; sent_at?: string }>,
            now,
            row,
          );
          if (cityCand) money.push(cityCand);
        } catch (e) { console.error("[aware] money failed:", (e as Error).message); }
      }
      const rows = (sends ?? []) as { channel: string; sent_at: string; critical: boolean; held: boolean }[];
      const said = rows.filter((r) => r.channel.startsWith("aware:"));
      // سطر واحد في اليوم كحد أقصى.
      if (said.some((r) => Date.parse(r.sent_at) > now.getTime() - 20 * 3_600_000)) { skipped++; continue; }
      const win = quietWindowOf(row?.sleep_bed, row?.sleep_wake);
      const today = rows.filter((r) => !r.critical && !r.held && Date.parse(r.sent_at) > now.getTime() - DAY).length;
      const hNow = hourIn(tz, now);
      const quiet = win.start > win.end ? hNow >= win.start || hNow < win.end : hNow >= win.start && hNow < win.end;

      const allAppts = buildFamilyAppointments((a.data ?? []) as FamilyApptRow[], famSignals.memberAppts, famSignals.aliases);
      const ownMeds = viewerMinor ? [] : ((m.data ?? []) as Med[]);
      const allMeds = [...ownMeds, ...famSignals.familyMeds];
      const allDoses = viewerMinor ? [] : ((d.data ?? []) as Dose);
      const viewerAlias = famSignals.aliases.get(uid);
      const backupCtx: BackupContext | null = famSignals.backupMembers.length > 1 || famSignals.activeDrivers.length > 0
        ? {
          viewerId: uid,
          viewerAliases: viewerAlias ? [viewerAlias] : [],
          members: famSignals.backupMembers,
          appointments: [
            ...((a.data ?? []) as FamilyApptRow[]).map((x) => ({ user_id: uid, for_person: x.for_person ?? null, starts_at: x.starts_at })),
            ...famSignals.memberAppts.map((x) => ({ user_id: x.user_id ?? null, for_person: x.for_person ?? null, starts_at: x.starts_at })),
          ],
          choreCounts: famSignals.choreCounts,
          careResponsibleIds: famSignals.careResponsibleIds,
          driverAvailable: famSignals.activeDrivers.length > 0,
          driverLabel: famSignals.activeDrivers[0]?.label ?? null,
        }
        : null;

      const cands = buildCandidates(allAppts, allDoses, allMeds, now, care, money, backupCtx, budgetLeft)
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
