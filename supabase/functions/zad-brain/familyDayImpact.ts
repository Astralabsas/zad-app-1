// Per-person decision impact (Decision Engine Row 3) and external fixed-institution guard
// (Row 8: clinics are never moved; school/official dates are asked about and never auto-moved).
// Pure helpers — zero I/O, zero model calls, zero surprise or private-medicine leaks.
import type { FamilyOrTask, TaskAssignment } from "../_shared/familyOrOptimizer.ts";
import { clock } from "../_shared/or/familyDayText.ts";
import { isSurprise } from "./execFamilyRelay.ts";
import type { Errand, Home, Ride } from "./familyDayNeeds.ts";
import { isMedical } from "./familyDaySaid.ts";
import { plain } from "./familyQuestion.ts";

export type ExternalInstitution = "clinic" | "school" | "official";

const TOY_OR_PLAY = /(?:^| )(?:لعبه|لعب|كارتون|فيلم|مسلسل|قصه)(?= |$)/;
// Everyday non-appointment contexts that contain words like مرور/كشف/دكتور/مستشفى/امتحان/سفارة/مدرسة.
const NON_FIXED_CONTEXT = new RegExp(
  [
    "(?:^| )(?:ال)?مرور علي(?= |$)",
    "(?:^| )زياره (?!(?:ال)?(?:دكتور|دكتوره|طبيب|طبيبه|عياده|مستوصف|مركز صحي|وحده صحيه))(?:.+ )?(?:في |ب)?(?:ال)?مستشفي(?= |$)",
    "(?:^| )كشف (?:ال)?(?:حساب|مرتب|مرتبات|راتب|رواتب|درجات|اسما|غياب|حضور|فواتير|بنك)(?= |$)",
    "(?:^| )(?:مذاكره|مراجعه|تحضير|استذكار) (?:ل)?(?:ال)?(?:امتحان|اختبار)",
    "(?:^| )(?:هديه|هدايا|قهوه|شاي|غدا|عشا|فطار|خروجه|قعده|عزومه) (?:مع |ل|لـ)?(?:ال)?(?:دكتور|دكتوره|طبيب|طبيبه)(?= |$)",
    "(?:^| )(?:تصوير(?!(?:ه)? (?:ال)?(?:اشعه|رنين|سونار|مقطعيه))|طباعه|نسخ|تجهيز|تجهيزات|شرا|شراء|لبس|هدوم|ملابس|فستان|حذا|جزمه|شنطه|كتب|مصاريف|اغراض|تورته|كيكه|هديه|هدايا)",
  ].join("|"),
);

const CLINIC_RE =
  /(?:^| )(?:ال)?(?:عياده|مستشفي|مستوصف|مركز (?:ال)?صحي|مركز (?:ال)?طبي|وحده (?:ال)?صحيه|معمل|مختبر|تحاليل|تحليل|اشعه|سونار|رنين|علاج (?:ال)?طبيعي|جلسه علاج|طبيب|طبيبه|دكتور|دكتوره|كشف|تطعيم|اسنان)(?= |$)|doctor|dentist|clinic|hospital/i;
const PARENTS_MEETING_RE =
  /(?:^| )(?:اجتماع (?:ال)?(?:اوليا|ولي امر|ابا|امهات|مدرسه|روضه|حضانه)|مجلس (?:ال)?(?:ابا|امهات|اوليا))(?= |$)|parents?\s*meeting|parent[\s-]teacher/i;
const SCHOOL_RE =
  /(?:^| )(?:اجتماع (?:ال)?(?:اوليا|ولي امر|ابا|امهات|مدرسه|روضه|حضانه|جامعه|كليه)|مجلس (?:ال)?(?:ابا|امهات|اوليا)|امتحان|اختبار|مقابله (?:ال)?(?:تقديم|مدرسه|جامعه|روضه|حضانه)|حفله? (?:ال)?(?:مدرسه|تخرج|روضه)|تقديم (?:في |ب)?(?:ال)?(?:مدرسه|جامعه|روضه|حضانه)|(?:ميعاد|معاد|موعد) (?:في |ب)?(?:ال)?(?:مدرسه|جامعه|كليه|روضه|حضانه))(?= |$)/;
const OFFICIAL_RE = new RegExp(
  [
    "(?:^| )(?:ال)?(?:سفاره|قنصليه|جوازات|مرور|سجل (?:ال)?مدني|احوال (?:ال)?مدنيه|احوال|ابشر|شهر (?:ال)?عقاري|محكمه|نيابه|تاشيره|فيزا|مطار|طياره|طائره|طيران|قطار)(?= |$)",
    "(?:^| )(?:مقابله (?:شغل|عمل)|انترفيو)(?= |$)",
    "(?:^| )تجديد (?:ال)?(?:رخصه|بطاقه|هويه|اقامه|جواز|جوازات|استماره)(?= |$)",
    "(?:^| )(?:ال)?فحص (?:ال)?دوري(?= |$)",
    "(?:^| )(?:ميعاد|معاد|موعد) (?:في |ب)?(?:ال)?بنك(?= |$)",
    "(?:^| )قطر (?:ال)?(?:اسكندريه|قاهره|صعيد|اسوان|اقصر|طنطا|منصوره|سويس|بورسعيد|دمياط|فيوم|رياض|دمام|حرمين)(?= |$)",
    "(?:^| )رحله (?:ال)?(?:طيران|سفر|جده|رياض|دمام|مكه|مدينه|ابها|دبي|ابوظبي|شارقه|دوحه|كويت|منامه|مسقط|قاهره|اسكندريه|اسوان|اقصر|شرم|غردقه|عمان|بيروت|لندن|باريس|اسطنبول)(?= |$)",
  ].join("|"),
);

/** Classifies appointments fixed by an external institution (clinic, school, official office). */
export function externalInstitutionKind(title: string, kind?: string | null): ExternalInstitution | null {
  if (kind === "medical") return "clinic";
  const p = plain(title);
  if (!p || TOY_OR_PLAY.test(p) || NON_FIXED_CONTEXT.test(p)) return null;
  if (CLINIC_RE.test(p) || isMedical(title)) return "clinic";
  if (SCHOOL_RE.test(p)) return "school";
  if (OFFICIAL_RE.test(p)) return "official";
  return null;
}

/** True for a parents' meeting where an adult attends on behalf of the child (child not needed). */
export function isParentsMeeting(title: string): boolean {
  const p = plain(title);
  return !!p && !TOY_OR_PLAY.test(p) && !NON_FIXED_CONTEXT.test(p) && PARENTS_MEETING_RE.test(p);
}

/** Clinics/labs/hospitals are hard-fixed: the solver may never shift or defer them. */
export const isClinicFixed = (title: string, kind?: string | null): boolean =>
  externalInstitutionKind(title, kind) === "clinic";

/** Any external institution appointment (clinic, school, or official): never auto-moved without asking. */
export const isExternallyFixed = (title: string, kind?: string | null): boolean =>
  externalInstitutionKind(title, kind) !== null;

/** Human questions for any school/clinic/official appointment the solver suggests shifting or deferring. */
export function externalFixedQuestions(assignments: readonly TaskAssignment[]): string[] {
  const out: string[] = [];
  for (const a of assignments) {
    if (a.action !== "shift" && a.action !== "defer") continue;
    const kind = externalInstitutionKind(a.taskTitle);
    if (!kind) continue;
    const owner = kind === "school" ? "المدرسة" : kind === "clinic" ? "العيادة" : "الجهة";
    const ask = a.action === "shift" ? `يبقى ${clock(a.assignedStartMin)}` : "يتأجل";
    out.push(`«${a.taskTitle}» ${owner} هي اللي محددة ميعاده: اسألهم الأول ينفع ${ask}؟`);
  }
  return out;
}

interface GivenItem {
  task: FamilyOrTask;
  who: { userId: string; alias: string };
}

const safeApptTitle = (title: string): string => isSurprise(title) ? "ميعاد" : `«${title}»`;

function rangeClock(startMin: number, endMin: number): string {
  const s = clock(startMin), e = clock(endMin);
  const sPeriod = s.slice(-1), ePeriod = e.slice(-1);
  return sPeriod === ePeriod ? `من ${s.slice(0, -2)} لـ${e}` : `من ${s} لـ${e}`;
}

function mergeRanges(slots: ReadonlyArray<{ startMin: number; endMin: number }>): Array<{ startMin: number; endMin: number }> {
  const sorted = [...slots].sort((a, b) => a.startMin - b.startMin || a.endMin - b.endMin);
  const merged: Array<{ startMin: number; endMin: number }> = [];
  for (const s of sorted) {
    const prev = merged[merged.length - 1];
    if (prev && s.startMin <= prev.endMin + 15) prev.endMin = Math.max(prev.endMin, s.endMin);
    else merged.push({ ...s });
  }
  return merged;
}

function shiftDeltaAr(deltaMin: number): string {
  const dir = deltaMin >= 0 ? "بعد ميعاده" : "قبل ميعاده";
  const abs = Math.abs(deltaMin);
  if (abs === 60) return `ساعة ${dir}`;
  if (abs === 120) return `ساعتين ${dir}`;
  if (abs === 30) return `نص ساعة ${dir}`;
  if (abs % 60 === 0) return `${abs / 60} ساعات ${dir}`;
  return `${abs} دقيقة ${dir}`;
}

const FEMALE_ALIAS = /^(?:ماما|امي|والدتي|تيتا|جدتي|اختي|مراتي|زوجتي|بنتي|خالتي|عمتي)$/;
const MALE_ALIAS = /^(?:بابا|ابويا|ابوي|والدي|جدو|جدي|اخويا|اخوي|جوزي|زوجي|عمو|خالو)$/;

function approvalPhrase(name: string, home: Home | null): string {
  const m = home?.members.find((x) => (x.alias ?? x.label) === name);
  const rel = m?.relation ?? "";
  const p = plain(name);
  if (["wife", "mother", "grandmother", "sister", "daughter"].includes(rel) || FEMALE_ALIAS.test(p)) return "ومستنيين موافقتها";
  if (["husband", "father", "grandfather", "brother", "son"].includes(rel) || MALE_ALIAS.test(p)) return "ومستنيين موافقته";
  return "ومستنيين موافقتهم";
}

interface PersonEffect {
  slots: Array<{ startMin: number; endMin: number }>;
  notes: string[];
  needsApproval: boolean;
  errandOnly: boolean;
}

/** Summarizes what changes for each affected person (children included), skipping unchanged items and caller-only days. */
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
  const effects = new Map<string, PersonEffect>();
  const entry = (label: string): PersonEffect => {
    let e = effects.get(label);
    if (!e) {
      e = { slots: [], notes: [], needsApproval: false, errandOnly: true };
      effects.set(label, e);
    }
    return e;
  };
  const addNote = (label: string, text: string) => {
    const e = entry(label);
    e.errandOnly = false;
    if (!e.notes.includes(text)) e.notes.push(text);
  };
  const addSlot = (label: string, startMin: number, endMin: number, approval: boolean, isErrand = false) => {
    const e = entry(label);
    e.slots.push({ startMin, endMin });
    if (approval) e.needsApproval = true;
    if (!isErrand) e.errandOnly = false;
  };
  const labelForUser = (uid: string | null | undefined, fallback?: string): string => {
    if (!uid || uid === i.me) return "إنت";
    const m = i.home?.members.find((x) => x.userId === uid);
    return m?.alias ?? m?.label ?? fallback ?? "فرد من البيت";
  };
  // Include the caller and every household member (including children whose appointment changes).
  const allowedName = (name: string): boolean => {
    if (!name || name === "إنت") return true;
    if (!i.home) return true;
    return i.home.members.some((x) => (x.alias ?? x.label) === name);
  };

  for (const a of i.assignments) {
    if (a.action === "keep") continue;
    const who = a.subjectName ? a.subjectName : labelForUser(a.ownerUserId);
    if (!allowedName(who)) continue;
    const title = safeApptTitle(a.taskTitle);
    if (a.action === "shift") {
      const orig = i.tasks.find((t) => t.id === a.taskId);
      const how = orig && orig.startMin !== a.assignedStartMin
        ? shiftDeltaAr(a.assignedStartMin - orig.startMin)
        : `اتنقل لـ${clock(a.assignedStartMin)}`;
      addNote(who, `${title} ${how}`);
    } else if (a.action === "defer") {
      addNote(who, `${title} اتأجل ليوم تاني`);
    } else if (a.action === "delegate_transport") {
      addNote(who, `${title} بتوصيلة خارجية الساعة ${clock(a.assignedStartMin)}`);
    }
  }

  for (const r of i.rides) {
    const driver = r.who ? labelForUser(r.who.userId, r.who.alias ?? undefined) : null;
    if (driver) {
      addSlot(driver, r.task.startMin, r.task.endMin, r.who!.userId !== i.me);
      if (r.task.subjectName && allowedName(r.task.subjectName) && r.task.subjectName !== driver) {
        addNote(r.task.subjectName, `توصيل بالعربية الساعة ${clock(r.task.startMin)}`);
      }
    } else if (allowedName(r.task.subjectName)) {
      addNote(r.task.subjectName || "البيت", `توصيلة خارجية الساعة ${clock(r.task.startMin)}`);
    }
  }

  for (const g of i.given) {
    if (allowedName(g.who.alias)) {
      addSlot(g.who.alias, g.task.startMin, g.task.endMin, true);
    }
  }

  if (i.errand?.who) {
    const who = labelForUser(i.errand.who.userId, i.errand.who.alias ?? undefined);
    // Keep errand summary privacy-safe (no medicine/grocery item names echoed outside the errand line).
    addSlot(who, i.errand.startMin, i.errand.startMin + 45, i.errand.who.userId !== i.me, true);
  }

  // No section when nobody else's day changes (only the caller has something to do).
  if (effects.size === 0 || ![...effects.keys()].some((k) => k !== "إنت")) return [];

  const lines: string[] = [];
  for (const [who, e] of effects.entries()) {
    const parts: string[] = [];
    if (e.slots.length > 0) {
      const ranges = mergeRanges(e.slots).map((r) => rangeClock(r.startMin, r.endMin)).join("، و");
      parts.push(e.errandOnly ? `مشوار ${ranges}` : ranges);
    }
    parts.push(...e.notes);
    if (who !== "إنت" && e.needsApproval) parts.push(approvalPhrase(who, i.home));
    lines.push(`- ${who}: ${parts.join("، ")}`);
  }
  return ["أثر القرار على كل فرد:", ...lines];
}
