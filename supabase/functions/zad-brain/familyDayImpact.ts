// Per-person decision impact (Decision Engine Row 3) and external fixed-institution guard
// (Row 8: clinics are never moved; school/official dates are asked about and never auto-moved).
// Pure helpers — zero I/O, zero model calls, zero surprise or private-medicine leaks.
import type { FamilyOrTask, TaskAssignment } from "../_shared/familyOrOptimizer.ts";
import { isMinorMeshMember } from "../_shared/familyAgentMesh.ts";
import { clock } from "../_shared/or/familyDayText.ts";
import { isSurprise } from "./execFamilyRelay.ts";
import type { Errand, Home, Ride } from "./familyDayNeeds.ts";
import { isMedical } from "./familyDaySaid.ts";
import { plain } from "./familyQuestion.ts";

export type ExternalInstitution = "clinic" | "school" | "official";

const TOY_OR_PLAY = /(?:^| )(?:لعبه|لعب|كارتون|فيلم|مسلسل|قصه)(?= |$)/;
const CLINIC_RE =
  /(?:^| )(?:ال)?(?:عياده|مستشفي|معمل|تحاليل|اشعه|علاج طبيعي|جلسه علاج|طبيب|طبيبه|دكتور|دكتوره|كشف|تطعيم)(?= |$)|doctor|dentist|clinic|hospital/i;
const SCHOOL_RE =
  /(?:^| )(?:اجتماع (?:اولياء?|ولي امر|الاباء?|المدرسه)|مجلس الاباء?|امتحان|اختبار|مقابله (?:ال)?(?:مدرسه|جامعه)|حفله? (?:ال)?(?:مدرسه|تخرج)|تقديم (?:ال)?(?:مدرسه|جامعه)|(?:ميعاد|معاد|موعد) (?:في |ب)?(?:ال)?(?:مدرسه|جامعه|كليه))(?= |$)/;
const OFFICIAL_RE =
  /(?:^| )(?:(?:ال)?(?:سفاره|قنصليه|جوازات|مرور|سجل مدني|شهر عقاري|محكمه|نيابه|تاشيره|فيزا|رحله طيران|مطار)|مقابله (?:شغل|عمل)|انترفيو)(?= |$)/;

/** Classifies appointments fixed by an external institution (clinic, school, official office). */
export function externalInstitutionKind(title: string, kind?: string | null): ExternalInstitution | null {
  if (kind === "medical") return "clinic";
  const p = plain(title);
  if (!p || TOY_OR_PLAY.test(p)) return null;
  if (isMedical(title) || CLINIC_RE.test(p)) return "clinic";
  if (SCHOOL_RE.test(p)) return "school";
  if (OFFICIAL_RE.test(p)) return "official";
  return null;
}

/** Clinics/labs/hospitals are hard-fixed: the solver may never shift or defer them. */
export const isClinicFixed = (title: string, kind?: string | null): boolean =>
  externalInstitutionKind(title, kind) === "clinic";

/** Any external institution appointment (clinic, school, or official): never auto-moved without asking. */
export const isExternallyFixed = (title: string, kind?: string | null): boolean =>
  externalInstitutionKind(title, kind) !== null;

/** Warnings for any school/clinic/official appointment the solver suggests shifting or deferring. */
export function externalFixedQuestions(assignments: readonly TaskAssignment[]): string[] {
  const out: string[] = [];
  for (const a of assignments) {
    if ((a.action !== "shift" && a.action !== "defer") || !isExternallyFixed(a.taskTitle)) continue;
    const change = a.action === "shift" ? `يتنقل لـ${clock(a.assignedStartMin)}` : "يتأجل";
    out.push(`تنبيه: «${a.taskTitle}» ميعاد جهة خارجية ومش هيتنقل لوحده — اسأل الجهة الأول ينفع ${change} ولا لأ.`);
  }
  return out;
}

interface GivenItem {
  task: FamilyOrTask;
  who: { userId: string; alias: string };
}

const safeApptTitle = (title: string): string => isSurprise(title) ? "ميعاد" : `«${title}»`;

/** Summarizes the concrete impact of today's plan on each involved person, respecting privacy. */
export function personImpactLines(i: {
  me: string;
  home: Home | null;
  tasks: readonly FamilyOrTask[];
  assignments: readonly TaskAssignment[];
  rides: readonly Ride[];
  errand: Errand | null;
  given: readonly GivenItem[];
}): string[] {
  if (i.tasks.length === 0 && !i.errand) return [];
  const effects = new Map<string, string[]>();
  const add = (label: string, text: string) => {
    const list = effects.get(label) ?? [];
    if (!list.includes(text)) list.push(text);
    effects.set(label, list);
  };
  const labelForUser = (uid: string | null | undefined, fallback?: string): string => {
    if (!uid || uid === i.me) return "إنت";
    const m = i.home?.members.find((x) => x.userId === uid);
    return m?.alias ?? m?.label ?? fallback ?? "فرد من البيت";
  };
  // Only include the caller and known adult household members — never minors or non-member strangers.
  const allowedName = (name: string): boolean => {
    if (!name || name === "إنت") return true;
    if (!i.home) return true;
    const m = i.home.members.find((x) => (x.alias ?? x.label) === name);
    return !!m && !isMinorMeshMember(m);
  };

  for (const a of i.assignments) {
    const who = a.subjectName ? a.subjectName : labelForUser(a.ownerUserId);
    if (!allowedName(who)) continue;
    const title = safeApptTitle(a.taskTitle);
    if (a.action === "keep") add(who, `${title} في ميعاده ${clock(a.assignedStartMin)}`);
    else if (a.action === "shift") add(who, `${title} يتنقل لـ${clock(a.assignedStartMin)}`);
    else if (a.action === "defer") add(who, `${title} يتأجل ليوم تاني`);
    else if (a.action === "delegate_transport") add(who, `${title} بتوصيلة خارجية`);
  }

  for (const r of i.rides) {
    const who = r.who ? labelForUser(r.who.userId, r.who.alias ?? undefined) : null;
    if (who) add(who, `توصيل بالعربية الساعة ${clock(r.task.startMin)}`);
    else if (allowedName(r.task.subjectName)) add(r.task.subjectName || "البيت", `توصيلة خارجية الساعة ${clock(r.task.startMin)}`);
  }

  for (const g of i.given) {
    if (allowedName(g.who.alias)) {
      add(g.who.alias, `${safeApptTitle(g.task.title)} الساعة ${clock(g.task.startMin)} (مستنية موافقة)`);
    }
  }

  if (i.errand?.who) {
    const who = labelForUser(i.errand.who.userId, i.errand.who.alias ?? undefined);
    // Keep errand summary concise and privacy-safe (no medicine/grocery item names echoed outside the errand line).
    add(who, `مشوار للبيت الساعة ${clock(i.errand.startMin)}`);
  }

  if (effects.size === 0) return [];
  return ["أثر القرار على كل فرد:", ...[...effects.entries()].map(([who, list]) => `- ${who}: ${list.join("؛ ")}`)];
}
