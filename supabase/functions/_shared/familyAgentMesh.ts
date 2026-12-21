// familyAgentMesh.ts — Family Agent-to-Agent Mesh (pure, zero-I/O domain module).
// Flag: ZAD_FAMILY_MESH (switches.ts).
//
// Provides:
//   1. buildMemberAgentHandoff — Member-to-member agent relay with target resolution,
//      child-safety guards, cross-home co-parenting checks, quiet hours (4.9), and attention cap (4.2).
//   2. buildCaretakerBindQuestion — Proactive single Arabic caretaker binding question with action chips.
//   3. suggestCalmMediation — Opt-in calm rephrase suggestion for harsh/blaming phrasing (never overwrites).
//   4. validateCrossHomeHandoff — Strict multi-home (2.7) co-parenting child-only boundary.

import { normalizeAr } from "./amazonNeeds.ts";
import { switchOn } from "./switches.ts";
import { resolvePartner, type FamilyPartner } from "./familyRelay.ts";

export const FAMILY_MESH_FLAG = "ZAD_FAMILY_MESH";
export const familyMeshEnabled = (): boolean => switchOn(FAMILY_MESH_FLAG);

/** Default daily attention cap aligned with 4.2 (attentionCap.ts). */
export const DEFAULT_ATTENTION_CAP = 6;
/** Last 2 slots of the daily cap are reserved for high-priority handoffs (4.2). */
export const HIGH_PRIORITY_RESERVED_SLOTS = 2;

export type HandoffKind =
  | "reminder"
  | "appointment_bind"
  | "alarm_request"
  | "calm_relay"
  | "coparent_sync"
  | "errand";

export type HandoffStatus =
  | "pending"
  | "delivered"
  | "accepted"
  | "declined"
  | "expired";

export type CrossHomeChildDomain =
  | "child_schedule"
  | "child_medicine"
  | "child_school"
  | "child_driver_trip";

export type HandoffDomain =
  | "general"
  | "schedule"
  | "reminder"
  | "alarm"
  | "financial"
  | "medical"
  | "personal_memory"
  | CrossHomeChildDomain;

export const CROSS_HOME_ALLOWED_DOMAINS: ReadonlySet<string> = new Set<CrossHomeChildDomain>([
  "child_schedule",
  "child_medicine",
  "child_school",
  "child_driver_trip",
]);

const PROTECTED_DOMAINS = new Set([
  "financial",
  "finance",
  "money",
  "budget",
  "medical",
  "health",
  "medicine",
  "pharmacy",
]);

const CAREGIVER_ROLES = new Set(["admin", "head", "owner", "parent"]);

export type AgeGroup = "child" | "teen" | "adult" | "elder";

export type EnergyPeak = "morning" | "afternoon" | "evening";

export interface ProtectedLifeBlock {
  startMin: number;
  endMin: number;
  reason: "rest" | "meds" | "study" | "quiet";
}

export interface MemberEnergyWindow {
  /** غير معروف = مفيش تفضيل وقت. */
  peak?: EnergyPeak;
  protectedBlocks?: readonly ProtectedLifeBlock[];
}

export interface MemberLifeProfile {
  ageGroup: AgeGroup;
  interests: readonly string[];
  needs: readonly string[];
  energyWindow?: MemberEnergyWindow;
}

export interface MeshMember extends FamilyPartner {
  familyId: string;
  personId?: string | null;
  memberKind?: "parent" | "adult" | "teen" | "child" | "elder" | null;
  birthYear?: number | null;
  /** family_members.child_mode (M1.10): when present it decides, whatever the role says. */
  childMode?: boolean | null;
  gender?: "female" | "male" | null;
  inQuietHours?: boolean;
  attentionUsedToday?: number;
  attentionCap?: number;
  lifeProfile?: MemberLifeProfile;
}

export function resolveMemberLifeProfile(
  member: Pick<MeshMember, "role" | "memberKind" | "birthYear" | "lifeProfile">,
  nowYear = new Date().getUTCFullYear(),
): MemberLifeProfile {
  if (member.lifeProfile) return member.lifeProfile;
  const role = String(member.role ?? "").trim().toLowerCase();
  const kind = String(member.memberKind ?? "").trim().toLowerCase();
  let ageGroup: AgeGroup = "adult";
  if (kind === "elder") {
    ageGroup = "elder";
  } else if (kind === "teen") {
    ageGroup = "teen";
  } else if (role === "child" || kind === "child") {
    ageGroup = "child";
  } else if (typeof member.birthYear === "number" && Number.isFinite(member.birthYear)) {
    const age = nowYear - member.birthYear;
    if (age < 13) ageGroup = "child";
    else if (age < 18) ageGroup = "teen";
    else if (age >= 65) ageGroup = "elder";
  }
  return {
    ageGroup,
    interests: [],
    needs: ageGroup === "elder" ? ["voice-first", "rest"] : [],
  };
}

export type HandoffToneStyle =
  | "playful_zado"
  | "respectful_brief"
  | "warm_voice_first"
  | "executive_card";

export interface FormattedMemberHandoffCopy {
  ageGroup: AgeGroup;
  style: HandoffToneStyle;
  textAr: string;
  voiceFirst: boolean;
  oneLine: boolean;
  /** True when money/health pressure wording was intentionally stripped for a child recipient. */
  sanitizedForChild: boolean;
}

const CHILD_PRESSURE_PATTERN =
  /(?:\d+\s*(?:جنيه|ريال|ر\.س|دولار|sar|egp|usd)|ميزاني[ةه]|مصروف|فلوس|تكل?ف[ةه]|فاتور[ةه]|ديون|ضغط|سكر|قلب|مرض|طوارئ\s*صحي[ةه])/gi;

/**
 * Adapts a dispatched handoff's tone & presentation to the recipient's age group and needs:
 * - child: playful, encouraging Zado tone with ZERO money/health pressure
 * - teen: brief, respectful, non-nagging tone
 * - elder: warm, calm, voice-first phrasing
 * - adult: concise 1-line executive card
 */
export function formatMemberHandoffCopy(
  profile: MemberLifeProfile,
  handoff: Pick<AgentHandoffRecord, "handoff_kind" | "payload">,
): FormattedMemberHandoffCopy {
  const rawMsg = String(handoff.payload?.message ?? "").replace(/\s+/g, " ").trim();
  const wantsVoice = profile.ageGroup === "elder" ||
    profile.needs.some((n) => n.toLowerCase().includes("voice"));

  if (profile.ageGroup === "child") {
    const hadPressure = CHILD_PRESSURE_PATTERN.test(rawMsg);
    const cleaned = rawMsg
      .replace(CHILD_PRESSURE_PATTERN, "")
      .replace(/\(\s*\)/g, "")
      .replace(/\s+/g, " ")
      .trim();
    const core = cleaned.length >= 3 ? cleaned : "يلا نجهّز للميعاد بتاعك";
    return {
      ageGroup: "child",
      style: "playful_zado",
      textAr: `يا بطل! زادو بيفكّرك بحب: ${core} 🌟`,
      voiceFirst: wantsVoice,
      oneLine: false,
      sanitizedForChild: hadPressure,
    };
  }

  if (profile.ageGroup === "teen") {
    const core = rawMsg || "عندك حاجة في جدولك";
    return {
      ageGroup: "teen",
      style: "respectful_brief",
      textAr: `تذكير سريع: ${core} — لو حابب نغيّر وقته قولي.`,
      voiceFirst: wantsVoice,
      oneLine: true,
      sanitizedForChild: false,
    };
  }

  if (profile.ageGroup === "elder") {
    const core = rawMsg || "في ميعاد مهم النهارده";
    return {
      ageGroup: "elder",
      style: "warm_voice_first",
      textAr: `أهلاً يا غالي، بكل هدوء بفكّرك: ${core}. تحب أسمّعها لك بالصوت أو أظبط لك المنبّه؟`,
      voiceFirst: true,
      oneLine: false,
      sanitizedForChild: false,
    };
  }

  // adult parent: concise 1-line executive card
  const core = (rawMsg || "إجراء عائلي مطلوب").slice(0, 140);
  return {
    ageGroup: "adult",
    style: "executive_card",
    textAr: `ملخص سريع: ${core}`,
    voiceFirst: wantsVoice,
    oneLine: true,
    sanitizedForChild: false,
  };
}

export function isMinorMeshMember(
  member: Pick<MeshMember, "role" | "memberKind" | "birthYear" | "childMode"> | null | undefined,
  nowYear = new Date().getUTCFullYear(),
): boolean {
  if (!member) return false;
  if (typeof member.childMode === "boolean") return member.childMode;
  const role = String(member.role ?? "").trim().toLowerCase();
  const kind = String(member.memberKind ?? "").trim().toLowerCase();
  if (role === "child" || kind === "child" || kind === "teen") return true;
  if (typeof member.birthYear === "number" && Number.isFinite(member.birthYear)) {
    return nowYear - member.birthYear < 18;
  }
  return false;
}

// ── 1. Multi-Home Co-Parenting Boundary (2.7) ───────────────────────────────────────────────

export interface CrossHomeValidationInput {
  fromFamilyId: string;
  toFamilyId: string;
  handoffKind: HandoffKind;
  domain: string;
  subjectPersonId?: string | null;
  hasActiveCustodyLink: boolean;
  senderIsMinor?: boolean;
}

export type CrossHomeValidationResult =
  | { allowed: true; reason: "ok" }
  | {
    allowed: false;
    reason:
      | "same_household"
      | "minor_sender_forbidden"
      | "no_custody_link"
      | "missing_shared_child"
      | "alarm_cross_home_forbidden"
      | "blocked_domain";
    messageAr: string;
  };

/**
 * Strict co-parenting boundary across separate households (2.7):
 * Allows ONLY shared-child schedule, medicine, school, and driver-trip handoffs.
 * Blocks finances, personal memory, non-child messages, and remote alarm overrides.
 */
export function validateCrossHomeHandoff(
  input: CrossHomeValidationInput,
): CrossHomeValidationResult {
  if (input.senderIsMinor) {
    return {
      allowed: false,
      reason: "minor_sender_forbidden",
      messageAr: "مرفوض: حساب القاصر لا يقدر يبعت تنسيق بين بيتين.",
    };
  }
  if (!input.hasActiveCustodyLink) {
    return {
      allowed: false,
      reason: "no_custody_link",
      messageAr: "مرفوض: مفيش ربط حضانة مشترك بين البيتين للتنسيق ده.",
    };
  }
  if (!input.subjectPersonId || !input.subjectPersonId.trim()) {
    return {
      allowed: false,
      reason: "missing_shared_child",
      messageAr: "مرفوض: التنسيق بين بيتين لازم يكون مرتبط بطفل مشترك محدد.",
    };
  }
  if (input.handoffKind === "alarm_request") {
    return {
      allowed: false,
      reason: "alarm_cross_home_forbidden",
      messageAr: "مرفوض: مينفعش تظبط منبّه على موبايل بيت تاني.",
    };
  }
  const normalizedDomain = String(input.domain ?? "").trim().toLowerCase();
  if (!CROSS_HOME_ALLOWED_DOMAINS.has(normalizedDomain)) {
    return {
      allowed: false,
      reason: "blocked_domain",
      messageAr:
        "مرفوض: التنسيق بين البيتين مسموح بس لجدول الطفل أو دواه أو مدرسته أو توصيلة السواق — مش مسموح للماليات أو الذاكرة الخاصة.",
    };
  }
  return { allowed: true, reason: "ok" };
}

// ── 2. Opt-In Calm Mediation ────────────────────────────────────────────────────────────────

export interface CalmMediationResult {
  flagged: boolean;
  severity: "none" | "mild" | "harsh";
  matchedSignals: string[];
  originalText: string;
  suggestedText: string | null;
  requiresExplicitApproval: true;
}

interface HarshPattern {
  signal: string;
  severity: "mild" | "harsh";
  regex: RegExp;
}

const HARSH_PATTERNS: readonly HarshPattern[] = [
  {
    signal: "insult",
    severity: "harsh",
    regex: /(يا\s*غبي|غبيه|فاشل|فاشله|مهمل|مهمله|تافه|مش\s*بتفهم|ما\s*بتفهمش|مبتفهمش|stupid|idiot|useless|lazy)/i,
  },
  {
    signal: "blame_generalization",
    severity: "mild",
    regex: /(عمرك\s*ما|دايم(?:ا|اً|ً)?\s*بتنس[يى]|مبتعملش\s*حاج[ةه]|مش\s*بتعمل\s*حاج[ةه]|غلطتك|انت\s*السبب|إنت\s*السبب|you\s+never|always\s+forget|your\s+fault)/i,
  },
  {
    signal: "frustration_escalation",
    severity: "mild",
    regex: /(زهقت\s*منك|تعبت\s*منك|قرفان\s*من|مش\s*طايق|مفيش\s*فايد[ةه]\s*فيك|sick\s+of\s+you|fed\s+up\s+with\s+you)/i,
  },
];

function extractPracticalRequest(raw: string): string {
  // Strip blaming/harsh prefixes while keeping the actionable core if present.
  let core = raw.trim();
  const stripPatterns = [
    /^(?:يا\s*غبي|غبي|مهمل|فاشل)\s*[,،!:-]*\s*/i,
    /(?:انت|إنت|انتي|إنتي)?\s*(?:عمرك\s*ما\s*بتفتكر|دايم(?:ا|اً|ً)?\s*بتنس[يى]|زهقت\s*منك|تعبت\s*منك|مبتعملش\s*حاج[ةه]|مش\s*بتفهم|غلطتك|انت\s*السبب|you\s+never\s+remember|you\s+always\s+forget|i(?:'m|\s+am)\s+sick\s+of\s+you)\s*[,،!.:؟-]*\s*/gi,
  ];
  for (const re of stripPatterns) {
    core = core.replace(re, " ").trim();
  }
  core = core.replace(/\s+/g, " ").replace(/^[،,:!.\-؟]+/, "").trim();
  return core;
}

/**
 * Detects harsh or blaming phrasing in partner/family relays and suggests a calmer,
 * constructive Arabic rephrase. NEVER silently overwrites the user's words:
 * always returns both `originalText` and `suggestedText` with `requiresExplicitApproval: true`.
 */
export function suggestCalmMediation(rawText: string): CalmMediationResult {
  const originalText = String(rawText ?? "").trim();
  if (!originalText) {
    return {
      flagged: false,
      severity: "none",
      matchedSignals: [],
      originalText,
      suggestedText: null,
      requiresExplicitApproval: true,
    };
  }

  const normalized = normalizeAr(originalText);
  const matchedSignals: string[] = [];
  let severity: "none" | "mild" | "harsh" = "none";

  for (const p of HARSH_PATTERNS) {
    if (p.regex.test(originalText) || p.regex.test(normalized)) {
      if (!matchedSignals.includes(p.signal)) matchedSignals.push(p.signal);
      if (p.severity === "harsh" || severity === "none") {
        severity = p.severity;
      }
    }
  }

  if (matchedSignals.length === 0) {
    return {
      flagged: false,
      severity: "none",
      matchedSignals: [],
      originalText,
      suggestedText: null,
      requiresExplicitApproval: true,
    };
  }

  const core = extractPracticalRequest(originalText);
  const hasUsefulCore = core.length >= 4 && core.length <= 240 && core !== originalText;
  const suggestedText = hasUsefulCore
    ? `ممكن نتفاهم بهدوء؟ محتاجين نرتّب موضوع: ${core}`
    : "ممكن نتكلم في الموضوع ده بهدوء ونشوف إزاي نرتّبه سوا؟";

  return {
    flagged: true,
    severity,
    matchedSignals,
    originalText,
    suggestedText,
    requiresExplicitApproval: true,
  };
}

// ── 3. Member-to-Member Agent Relay ─────────────────────────────────────────────────────────

export type HandoffDeliveryPlan =
  | "deliver_now"
  | "queue_after_quiet_hours"
  | "hold_for_evening_digest";

export interface AgentHandoffRecord {
  family_id: string;
  from_user_id: string;
  to_user_id: string;
  subject_person_id: string | null;
  handoff_kind: HandoffKind;
  payload: Record<string, unknown>;
  mediation_suggested_text: string | null;
  status: HandoffStatus;
  cross_home_child_only: boolean;
  respects_quiet_hours: boolean;
}

export interface BuildMemberHandoffInput {
  sender: MeshMember;
  members: readonly MeshMember[];
  targetHint: string;
  message: string;
  handoffKind?: HandoffKind;
  domain?: HandoffDomain;
  subjectPersonId?: string | null;
  scheduledAtIso?: string | null;
  priority?: "low" | "normal" | "high";
  critical?: boolean;
  respectsQuietHours?: boolean;
  crossHomeChildOnly?: boolean;
  hasActiveCustodyLink?: boolean;
  enableCalmMediation?: boolean;
  extraPayload?: Record<string, unknown>;
}

export type BuildMemberHandoffResult =
  | {
    ok: true;
    target: MeshMember;
    handoff: AgentHandoffRecord;
    deliveryPlan: HandoffDeliveryPlan;
    deliveryNoteAr: string;
    mediation: CalmMediationResult | null;
    requiresSenderApproval: boolean;
  }
  | {
    ok: false;
    reason:
      | "flag_disabled"
      | "empty_message"
      | "no_target"
      | "ambiguous_target"
      | "self_handoff"
      | "child_override_forbidden"
      | "cross_home_blocked";
    messageAr: string;
    candidates?: readonly MeshMember[];
  };

function computeDeliveryPlan(
  target: MeshMember,
  respectsQuietHours: boolean,
  priority: "low" | "normal" | "high",
  critical: boolean,
): { plan: HandoffDeliveryPlan; noteAr: string } {
  if (critical) {
    return { plan: "deliver_now", noteAr: "هتتوصل فوراً لأنها أولوية عاجلة." };
  }
  if (respectsQuietHours && target.inQuietHours) {
    return {
      plan: "queue_after_quiet_hours",
      noteAr: "هتتوصل من وكيل المستلم بعد انتهاء ساعات الهدوء.",
    };
  }
  const cap = target.attentionCap ?? DEFAULT_ATTENTION_CAP;
  const used = target.attentionUsedToday ?? 0;
  const normalLimit = Math.max(1, cap - HIGH_PRIORITY_RESERVED_SLOTS);
  const capped = priority === "high" ? used >= cap : used >= normalLimit;
  if (capped) {
    return {
      plan: "hold_for_evening_digest",
      noteAr: "وصل لحد الرسائل اليومي — هتدخل في ملخص المساء بتاع وكيله.",
    };
  }
  return { plan: "deliver_now", noteAr: "هتتوصل مباشرة من وكيل زاد بتاع المستلم." };
}

/**
 * Builds a structured inter-member agent handoff (e.g., Mom tells her agent
 * "فكّر أحمد بالدرس الساعة ٥"). Resolves target member cleanly, validates
 * permissions/child-safety & co-parenting boundaries, and respects quiet hours (4.9)
 * and attention cap (4.2).
 */
export function buildMemberAgentHandoff(
  input: BuildMemberHandoffInput,
  opts: { enabled?: boolean; nowYear?: number } = {},
): BuildMemberHandoffResult {
  const enabled = opts.enabled ?? familyMeshEnabled();
  if (!enabled) {
    return {
      ok: false,
      reason: "flag_disabled",
      messageAr: "ميزة ربط وكلاء العيلة مش مفعّلة دلوقتي (ZAD_FAMILY_MESH=0).",
    };
  }

  const message = String(input.message ?? "").trim();
  if (!message) {
    return {
      ok: false,
      reason: "empty_message",
      messageAr: "محتاج أعرف الرسالة أو التذكير اللي عايز تبعته.",
    };
  }

  const others = input.members.filter((m) => m.userId !== input.sender.userId);
  const resolved = resolvePartner(others, input.targetHint, input.sender.householdRole ?? input.sender.role);

  if (resolved.kind === "none") {
    // Check if hint matched the sender themselves.
    const selfCheck = resolvePartner([input.sender], input.targetHint, input.sender.householdRole ?? input.sender.role);
    if (selfCheck.kind === "ok") {
      return {
        ok: false,
        reason: "self_handoff",
        messageAr: "التذكير ده ليك إنت — مش محتاج تسليم لوكيل تاني.",
      };
    }
    return {
      ok: false,
      reason: "no_target",
      messageAr: "مالقيتش فرد بالاسم ده في العيلة — وضّحلي تقصد مين بالظبط.",
    };
  }

  if (resolved.kind === "ambiguous") {
    const candidates = others.filter((m) => resolved.candidates.some((c) => c.userId === m.userId));
    const names = candidates.map((c) => c.alias || c.label || c.role || "فرد").join(" ولا ");
    return {
      ok: false,
      reason: "ambiguous_target",
      messageAr: `تقصد مين بالظبط: ${names}؟`,
      candidates,
    };
  }

  const target = others.find((m) => m.userId === resolved.partner.userId)!;
  const handoffKind: HandoffKind = input.handoffKind ?? "reminder";
  const domain: HandoffDomain = input.domain ?? (handoffKind === "alarm_request" ? "alarm" : "reminder");
  const nowYear = opts.nowYear ?? new Date().getUTCFullYear();

  const senderIsMinor = isMinorMeshMember(input.sender, nowYear);
  const targetIsMinor = isMinorMeshMember(target, nowYear);

  // Child-safety guard: minors cannot create financial/health/alarm overrides for adults.
  if (senderIsMinor && !targetIsMinor) {
    if (handoffKind === "alarm_request" || PROTECTED_DOMAINS.has(domain.toLowerCase())) {
      return {
        ok: false,
        reason: "child_override_forbidden",
        messageAr: "مرفوض: حساب القاصر لا يقدر يبعت أمر مالي أو طبي أو منبّه على موبايل شخص بالغ.",
      };
    }
  }

  const isCrossHome = input.crossHomeChildOnly === true || input.sender.familyId !== target.familyId;
  if (isCrossHome) {
    const check = validateCrossHomeHandoff({
      fromFamilyId: input.sender.familyId,
      toFamilyId: target.familyId,
      handoffKind,
      domain,
      subjectPersonId: input.subjectPersonId,
      hasActiveCustodyLink: input.hasActiveCustodyLink === true,
      senderIsMinor,
    });
    if (!check.allowed) {
      return {
        ok: false,
        reason: "cross_home_blocked",
        messageAr: check.messageAr,
      };
    }
  }

  const respectsQuietHours = input.respectsQuietHours ?? true;
  const priority = input.priority ?? (handoffKind === "alarm_request" || domain === "child_medicine" ? "high" : "normal");
  const critical = input.critical === true;
  const { plan: deliveryPlan, noteAr: deliveryNoteAr } = computeDeliveryPlan(
    target,
    respectsQuietHours,
    priority,
    critical,
  );

  const mediation = input.enableCalmMediation !== false ? suggestCalmMediation(message) : null;
  const flaggedMediation = mediation?.flagged ? mediation : null;
  const finalKind: HandoffKind = isCrossHome
    ? "coparent_sync"
    : flaggedMediation && handoffKind === "reminder"
      ? "calm_relay"
      : handoffKind;

  const handoff: AgentHandoffRecord = {
    family_id: input.sender.familyId,
    from_user_id: input.sender.userId,
    to_user_id: target.userId,
    subject_person_id: input.subjectPersonId ?? target.personId ?? null,
    handoff_kind: finalKind,
    payload: {
      domain,
      message,
      priority,
      delivery_plan: deliveryPlan,
      ...(input.scheduledAtIso ? { scheduled_at: input.scheduledAtIso } : {}),
      ...(input.extraPayload ? input.extraPayload : {}),
    },
    mediation_suggested_text: flaggedMediation?.suggestedText ?? null,
    status: "pending",
    cross_home_child_only: isCrossHome,
    respects_quiet_hours: respectsQuietHours,
  };

  return {
    ok: true,
    target,
    handoff,
    deliveryPlan,
    deliveryNoteAr,
    mediation: flaggedMediation,
    requiresSenderApproval: Boolean(flaggedMediation) || handoffKind === "alarm_request",
  };
}

// ── 4. Proactive Caretaker Binding Question ─────────────────────────────────────────────────

export type FamilyEventKind = "appointment" | "exam" | "doctor" | "outing" | "school" | "lesson";

export interface CaretakerBindEvent {
  kind: FamilyEventKind;
  subjectName: string;
  subjectMemberId?: string | null;
  subjectPersonId?: string | null;
  title?: string | null;
  timeLabel?: string | null;
  hasDriver?: boolean;
}

export interface CaretakerActionChip {
  id: "remind_member" | "request_member_alarm" | "notify_driver" | "skip";
  labelAr: string;
  handoffKind: HandoffKind | null;
}

export interface CaretakerBindQuestion {
  caretakerUserId: string;
  caretakerName: string;
  questionAr: string;
  chips: CaretakerActionChip[];
  handoffKind: "appointment_bind";
  subjectPersonId: string | null;
}

function isFemaleCaretaker(m: MeshMember): boolean {
  if (m.gender === "female") return true;
  if (m.gender === "male") return false;
  const r = normalizeAr(m.householdRole ?? m.role ?? m.relation ?? "");
  return r.includes("mother") || r.includes("mom") || r.includes("wife") || r.includes("ماما") || r.includes("ام") || r.includes("زوجه");
}

function pickPrimaryCaretaker(
  members: readonly MeshMember[],
  subjectMemberId?: string | null,
  nowYear = new Date().getUTCFullYear(),
): MeshMember | null {
  const adults = members.filter(
    (m) => m.memberId !== subjectMemberId && !isMinorMeshMember(m, nowYear),
  );
  if (adults.length === 0) return null;
  // Prefer mother/female caregiver first, then any caregiver role, then first adult.
  const mom = adults.find((m) => isFemaleCaretaker(m));
  if (mom) return mom;
  const caregiver = adults.find(
    (m) =>
      CAREGIVER_ROLES.has(String(m.role ?? "").toLowerCase()) ||
      String(m.memberKind ?? "").toLowerCase() === "parent",
  );
  return caregiver ?? adults[0];
}

function describeEventAr(event: CaretakerBindEvent): string {
  const custom = String(event.title ?? "").trim();
  if (custom) return custom;
  switch (event.kind) {
    case "doctor":
      return "ميعاد دكتور";
    case "exam":
      return "امتحان";
    case "outing":
      return "خروجة";
    case "school":
      return "المدرسة";
    case "lesson":
      return "درس";
    default:
      return "ميعاد";
  }
}

/**
 * Generates ONE concise Arabic caretaker binding question when a family member has an
 * appointment, exam, doctor visit, or outing — with concrete action chips.
 * Returns null when ZAD_FAMILY_MESH is OFF or no caretaker exists.
 */
export function buildCaretakerBindQuestion(
  event: CaretakerBindEvent,
  members: readonly MeshMember[],
  opts: { enabled?: boolean; nowYear?: number } = {},
): CaretakerBindQuestion | null {
  const enabled = opts.enabled ?? familyMeshEnabled();
  if (!enabled) return null;

  const subject = String(event.subjectName ?? "").trim();
  if (!subject) return null;

  const caretaker = pickPrimaryCaretaker(members, event.subjectMemberId, opts.nowYear);
  if (!caretaker) return null;

  const female = isFemaleCaretaker(caretaker);
  const askVerb = female ? "تحبي" : "تحب";
  const eventLabel = describeEventAr(event);
  const timePart = event.timeLabel?.trim() ? ` ${event.timeLabel.trim()}` : "";
  const includeDriver = Boolean(event.hasDriver) || event.kind === "outing" || event.kind === "doctor";

  const chips: CaretakerActionChip[] = [
    { id: "remind_member", labelAr: "أفكّره", handoffKind: "reminder" },
    { id: "request_member_alarm", labelAr: "أظبط له منبه", handoffKind: "alarm_request" },
  ];
  if (includeDriver) {
    chips.push({ id: "notify_driver", labelAr: "أبلغ السواق", handoffKind: "appointment_bind" });
  }
  chips.push({ id: "skip", labelAr: "لأ شكراً", handoffKind: null });

  const questionAr = includeDriver
    ? `${subject} عنده ${eventLabel}${timePart} — ${askVerb} أفكّره، أظبط له منبه، ولا أبلغ السواق؟`
    : `${subject} عنده ${eventLabel}${timePart} — ${askVerb} أفكّره ولا أظبط له منبه؟`;

  return {
    caretakerUserId: caretaker.userId,
    caretakerName: caretaker.alias || caretaker.label || (female ? "ماما" : "ولي الأمر"),
    questionAr,
    chips,
    handoffKind: "appointment_bind",
    subjectPersonId: event.subjectPersonId ?? null,
  };
}
