// nativeClockAction.ts — Natural Arabic & English parser + validator for Android
// phone Clock / Alarm & Timer actions (reuses ZAD_NATIVE_ALARM, default OFF).
//
// Aligns 100% with:
//   - supabase/functions/zad-brain/nativeAlarm.ts (ISO days 1=Mon..7=Sun, data-only FCM)
//   - zad_flutter/lib/shared/alerts/data/native_alarm.dart (`zad/alarm` MethodChannel, java.util.Calendar days 1=Sun..7=Sat)
//   - MainActivity.kt (`AlarmClock.ACTION_SET_ALARM` & future `AlarmClock.ACTION_SET_TIMER`)
//
// Privacy: zero PII is ever logged by this module.

export const NATIVE_CLOCK_FLAG = "ZAD_NATIVE_ALARM";
export const nativeClockEnabled = (): boolean => Deno.env.get(NATIVE_CLOCK_FLAG) === "1";

export const SET_NATIVE_ALARM_ACTION = "SET_NATIVE_ALARM" as const;
export const SET_NATIVE_TIMER_ACTION = "SET_NATIVE_TIMER" as const;
export const NATIVE_CLOCK_CHANNEL = "zad/alarm" as const;

export const MAX_LABEL_LENGTH = 80;
export const MIN_TIMER_SECONDS = 1;
export const MAX_TIMER_SECONDS = 86_400; // 24 hours

export interface NativeAlarmAction {
  action: typeof SET_NATIVE_ALARM_ACTION;
  hour: number; // 0..23
  minute: number; // 0..59
  label: string;
  /** ISO day numbers: 1=Monday ... 7=Sunday. Empty means one-off. */
  days: number[];
  /** Optional family member hint for cross-agent alarm handoff (familyAgentMesh.ts). */
  targetMember?: string;
}

export interface NativeTimerAction {
  action: typeof SET_NATIVE_TIMER_ACTION;
  durationSeconds: number; // 1..86400
  label: string;
}

export type NativeClockAction = NativeAlarmAction | NativeTimerAction;

export type ClockValidationResult<T extends NativeClockAction> =
  | { ok: true; value: T }
  | { ok: false; error: string };

export interface AlarmMethodChannelCall {
  channel: typeof NATIVE_CLOCK_CHANNEL;
  method: "setAlarm";
  args: {
    hour: number;
    minute: number;
    label: string;
    /** java.util.Calendar days: 1=Sunday ... 7=Saturday (matches MainActivity.kt). */
    days: number[];
  };
}

export interface TimerMethodChannelCall {
  channel: typeof NATIVE_CLOCK_CHANNEL;
  method: "setTimer";
  args: {
    durationSeconds: number;
    label: string;
  };
}

export type ClockMethodChannelCall = AlarmMethodChannelCall | TimerMethodChannelCall;

/** ISO day (1=Mon..7=Sun) -> java.util.Calendar day (1=Sun..7=Sat). Matches native_alarm.dart. */
export function isoDayToCalendarDay(isoDay: number): number {
  return isoDay === 7 ? 1 : isoDay + 1;
}

const ARABIC_DIGITS = "٠١٢٣٤٥٦٧٨٩";

/** Convert Eastern Arabic / Persian numerals to ASCII digits. */
export function toAsciiDigits(text: string): string {
  return text
    .replace(/[٠-٩]/g, (d) => String(ARABIC_DIGITS.indexOf(d)))
    .replace(/[۰-۹]/g, (d) => String(d.charCodeAt(0) - 0x06f0));
}

const DAY_NAMES: Record<string, number> = {
  "الاتنين": 1, "الاثنين": 1, "اتنين": 1, "اثنين": 1, "monday": 1, "mon": 1,
  "التلات": 2, "الثلاثاء": 2, "تلات": 2, "ثلاثاء": 2, "tuesday": 2, "tue": 2,
  "الاربع": 3, "الأربعاء": 3, "الاربعاء": 3, "اربع": 3, "أربعاء": 3, "wednesday": 3, "wed": 3,
  "الخميس": 4, "خميس": 4, "thursday": 4, "thu": 4,
  "الجمعة": 5, "الجمعه": 5, "جمعة": 5, "جمعه": 5, "friday": 5, "fri": 5,
  "السبت": 6, "سبت": 6, "saturday": 6, "sat": 6,
  "الحد": 7, "الأحد": 7, "الاحد": 7, "احد": 7, "أحد": 7, "sunday": 7, "sun": 7,
};

/** Non-person nouns that commonly follow "لـ" / "for" as an alarm label rather than a target person. */
const LABEL_ONLY_WORDS = new Set([
  "المدرسة", "المدرسه", "مدرسة", "مدرسه",
  "الشغل", "شغل", "العمل", "عمل",
  "الفجر", "فجر", "الصلاة", "الصلاه", "صلاة", "صلاه",
  "الدوا", "الدواء", "دوا", "دواء", "العلاج", "علاج",
  "الدكتور", "دكتور", "العيادة", "العياده",
  "الدرس", "درس", "الامتحان", "امتحان",
  "السفر", "سفر", "المطار", "مطار",
  "الفرن", "فرن", "الأكل", "الاكل", "الطبخ", "طبخ", "الغسالة", "الغساله",
  "التمرين", "تمرين", "النادي", "نادي",
  "school", "work", "fajr", "prayer", "medicine", "doctor", "exam", "oven", "cooking", "gym", "flight",
]);

function cleanLabel(raw: unknown, fallback: string): string {
  const s = String(raw ?? "").replace(/\s+/g, " ").trim().slice(0, MAX_LABEL_LENGTH);
  return s || fallback;
}

// ── Strict Validators ───────────────────────────────────────────────────────────────────────

export function validateNativeAlarmAction(
  input: unknown,
): ClockValidationResult<NativeAlarmAction> {
  const i = (input ?? {}) as Record<string, unknown>;
  const hour = typeof i.hour === "string" && i.hour.trim() !== "" ? Number(i.hour) : i.hour;
  const minute = typeof i.minute === "string" && i.minute.trim() !== "" ? Number(i.minute) : i.minute;

  if (typeof hour !== "number" || !Number.isInteger(hour) || hour < 0 || hour > 23) {
    return { ok: false, error: "مرفوض: الساعة لازم تكون رقم صحيح من ٠ لـ٢٣." };
  }
  if (typeof minute !== "number" || !Number.isInteger(minute) || minute < 0 || minute > 59) {
    return { ok: false, error: "مرفوض: الدقايق لازم تكون رقم صحيح من ٠ لـ٥٩." };
  }

  const label = typeof i.label === "string" ? i.label.trim().slice(0, MAX_LABEL_LENGTH) : "";
  if (!label) {
    return { ok: false, error: "مرفوض: لازم اسم للمنبّه (label)." };
  }

  const days: number[] = [];
  if (i.days !== undefined && i.days !== null) {
    if (!Array.isArray(i.days)) {
      return { ok: false, error: "مرفوض: الأيام لازم تكون قايمة (١=الاتنين … ٧=الأحد أو أسماء الأيام)." };
    }
    for (const d of i.days) {
      const n = typeof d === "number"
        ? d
        : typeof d === "string"
          ? (/^\d+$/.test(d.trim()) ? Number(d.trim()) : (DAY_NAMES[d.trim().toLowerCase()] ?? NaN))
          : NaN;
      if (!Number.isInteger(n) || n < 1 || n > 7) {
        return { ok: false, error: "مرفوض: يوم غير معروف في قايمة الأيام." };
      }
      if (!days.includes(n)) days.push(n);
    }
    days.sort((a, b) => a - b);
  }

  const targetMember = typeof i.targetMember === "string" && i.targetMember.trim()
    ? i.targetMember.trim().slice(0, 60)
    : undefined;

  return {
    ok: true,
    value: {
      action: SET_NATIVE_ALARM_ACTION,
      hour,
      minute,
      label,
      days,
      ...(targetMember ? { targetMember } : {}),
    },
  };
}

export function validateNativeTimerAction(
  input: unknown,
): ClockValidationResult<NativeTimerAction> {
  const i = (input ?? {}) as Record<string, unknown>;
  const rawSec = typeof i.durationSeconds === "string" && i.durationSeconds.trim() !== ""
    ? Number(i.durationSeconds)
    : i.durationSeconds;

  if (
    typeof rawSec !== "number" ||
    !Number.isInteger(rawSec) ||
    rawSec < MIN_TIMER_SECONDS ||
    rawSec > MAX_TIMER_SECONDS
  ) {
    return {
      ok: false,
      error: "مرفوض: مدة التايمر لازم تكون رقم صحيح بالثواني بين ١ ثانية و٢٤ ساعة (٨٦٤٠٠ ثانية).",
    };
  }

  const label = typeof i.label === "string" ? i.label.trim().slice(0, MAX_LABEL_LENGTH) : "";
  if (!label) {
    return { ok: false, error: "مرفوض: لازم اسم للتايمر (label)." };
  }

  return {
    ok: true,
    value: {
      action: SET_NATIVE_TIMER_ACTION,
      durationSeconds: rawSec,
      label,
    },
  };
}

// ── MethodChannel & FCM Contract Serialization ──────────────────────────────────────────────

export function toAlarmMethodChannelCall(action: NativeAlarmAction): AlarmMethodChannelCall {
  return {
    channel: NATIVE_CLOCK_CHANNEL,
    method: "setAlarm",
    args: {
      hour: action.hour,
      minute: action.minute,
      label: action.label,
      days: action.days.map(isoDayToCalendarDay),
    },
  };
}

export function toTimerMethodChannelCall(action: NativeTimerAction): TimerMethodChannelCall {
  return {
    channel: NATIVE_CLOCK_CHANNEL,
    method: "setTimer",
    args: {
      durationSeconds: action.durationSeconds,
      label: action.label,
    },
  };
}

export function toMethodChannelCall(action: NativeClockAction): ClockMethodChannelCall {
  return action.action === SET_NATIVE_ALARM_ACTION
    ? toAlarmMethodChannelCall(action)
    : toTimerMethodChannelCall(action);
}

/** Exact FCM data-only map matching zad-brain/nativeAlarm.ts & native_alarm.dart. */
export function toFcmClockPayload(action: NativeClockAction): Record<string, string> {
  if (action.action === SET_NATIVE_ALARM_ACTION) {
    return {
      action: SET_NATIVE_ALARM_ACTION,
      hour: String(action.hour),
      minute: String(action.minute),
      label: action.label,
      days: JSON.stringify(action.days),
    };
  }
  return {
    action: SET_NATIVE_TIMER_ACTION,
    durationSeconds: String(action.durationSeconds),
    label: action.label,
  };
}

// ── Natural Arabic & English Parser ─────────────────────────────────────────────────────────

const TIMER_TRIGGER = /(تايمر|تيمر|مؤقت|موقّت|عدّاد|عداد|\btimer\b|\bcountdown\b)/i;
const ALARM_TRIGGER = /(منبّ?ه|صحّ?يني|صحّ?ينا|صحّ?ي\s+|اصحى|أصحى|اقوم|\balarm\b|\bwake\s+(?:me|up)\b|\bwake\s+\S+)/i;

function parseTimerDurationSeconds(ascii: string): number | null {
  let total = 0;
  let matched = false;

  // Arabic fractional hour phrases
  if (/(?:ساعة|ساعه)\s*(?:و\s*)?(?:نص|نصف)/.test(ascii)) {
    total += 5400;
    matched = true;
  } else if (/(?:ساعة|ساعه)\s*(?:إلا|الا)\s*ربع/.test(ascii)) {
    total += 2700;
    matched = true;
  } else if (/(?:نص|نصف)\s*(?:ساعة|ساعه)/.test(ascii)) {
    total += 1800;
    matched = true;
  } else if (/ربع\s*(?:ساعة|ساعه)/.test(ascii)) {
    total += 900;
    matched = true;
  } else if (/(?:تلت|ثلث)\s*(?:ساعة|ساعه)/.test(ascii)) {
    total += 1200;
    matched = true;
  } else if (/ساعتين/.test(ascii)) {
    total += 7200;
    matched = true;
  }

  // Explicit hours: e.g., "2 hours", "2h", "3 ساعات", or bare "ساعة" if no fraction matched
  const hourMatches = [...ascii.matchAll(/(\d+)\s*(?:ساعات|ساعة|ساعه|hours?|hrs?|h\b)/gi)];
  for (const m of hourMatches) {
    total += Number(m[1]) * 3600;
    matched = true;
  }
  if (!matched && /(?:^|\s)(?:ساعة|ساعه)(?:\s|$)/.test(ascii)) {
    total += 3600;
    matched = true;
  }

  // Dual minutes / bare minute
  if (/دقيقتين/.test(ascii)) {
    total += 120;
    matched = true;
  }
  const minMatches = [...ascii.matchAll(/(\d+)\s*(?:دقايق|دقائق|دقيقة|دقيقه|minutes?|mins?|m\b)/gi)];
  for (const m of minMatches) {
    total += Number(m[1]) * 60;
    matched = true;
  }
  if (minMatches.length === 0 && !/دقيقتين/.test(ascii) && /(?:^|\s)(?:دقيقة|دقيقه)(?:\s|$)/.test(ascii)) {
    total += 60;
    matched = true;
  }

  // Seconds
  const secMatches = [...ascii.matchAll(/(\d+)\s*(?:ثواني|ثانية|ثانيه|seconds?|secs?|s\b)/gi)];
  for (const m of secMatches) {
    total += Number(m[1]);
    matched = true;
  }

  return matched ? total : null;
}

function extractTimerLabel(ascii: string): string {
  // Arabic "لل<شيء>" or "لـ <شيء>" or "بتاع <شيء>"
  const arFor = ascii.match(/(?:لل|لـ\s*|بتاع\s+|عشان\s+)([^\d,،.!؟]+)$/);
  if (arFor) {
    const raw = arFor[1].trim();
    const restored = ascii.includes(`لل${raw}`) ? `ال${raw}` : raw;
    return cleanLabel(restored, "مؤقت زاد");
  }
  // English "for <label>" (not followed by a duration digit)
  const enFor = ascii.match(/\bfor\s+(?!\d)([a-zA-Z][a-zA-Z0-9\s-]{1,40})$/i);
  if (enFor) {
    return cleanLabel(enFor[1], "Timer");
  }
  return /[a-zA-Z]/.test(ascii) && !/[\u0600-\u06FF]/.test(ascii) ? "Timer" : "مؤقت زاد";
}

function parseDays(ascii: string): number[] {
  if (/كل\s*يوم|\bevery\s*day\b|\bdaily\b/i.test(ascii)) {
    return [1, 2, 3, 4, 5, 6, 7];
  }
  if (/أيام\s*(?:الشغل|الدراسة|الدراسه)|ايام\s*(?:الشغل|الدراسة|الدراسه)/i.test(ascii)) {
    // MENA Sun-Thu work/school week (ISO: Mon=1, Tue=2, Wed=3, Thu=4, Sun=7)
    return [1, 2, 3, 4, 7];
  }
  if (/\bweekdays\b/i.test(ascii)) {
    return [1, 2, 3, 4, 5];
  }
  if (/\bweekends?\b/i.test(ascii)) {
    return [5, 6];
  }

  const found: number[] = [];
  const tokens = ascii.toLowerCase().split(/[\s,،و]+/).filter(Boolean);
  for (const tok of tokens) {
    const day = DAY_NAMES[tok];
    if (day && !found.includes(day)) found.push(day);
  }
  found.sort((a, b) => a - b);
  return found;
}

function parseAlarmTime(ascii: string): { hour: number; minute: number } | null {
  let hour: number | null = null;
  let minute = 0;

  // 1) Explicit HH:MM
  const hhmm = ascii.match(/(?:^|\s)(\d{1,2}):(\d{2})(?:\s|$)/);
  if (hhmm) {
    hour = Number(hhmm[1]);
    minute = Number(hhmm[2]);
  } else {
    // 2) Spoken Arabic/English hour + optional fraction ("٦ ونص", "٧ وربع", "٨ إلا ربع", "7 am", "الساعة 7")
    const spoken = ascii.match(
      /(?:الساعة|الساعه|at|for|على|منبّ?ه|صحّ?يني|صحّ?ينا|صحّ?ي\s+\S+|ل\S+)?\s*(\d{1,2})\s*(?:(و\s*(?:نص|نصف)|و\s*ربع|و\s*(?:تلت|ثلث)|(?:إلا|الا)\s*ربع|(?:إلا|الا)\s*(?:تلت|ثلث)|(?:إلا|الا)\s*خمس[ةه]))?(?:\s*(am|pm|a\.m\.|p\.m\.|الصبح|صباح[ااً]?|الفجر|فجر|الضهر|الظهر|العصر|المغرب|بالليل|بليل|مساء[ااً]?))?/i,
    );
    if (spoken) {
      hour = Number(spoken[1]);
      const frac = spoken[2]?.replace(/\s+/g, "") ?? "";
      if (/ونص/.test(frac)) minute = 30;
      else if (/وربع/.test(frac)) minute = 15;
      else if (/و(?:تلت|ثلث)/.test(frac)) minute = 20;
      else if (/(?:إلا|الا)ربع/.test(frac)) {
        minute = 45;
        hour = hour === 0 ? 23 : hour - 1;
      } else if (/(?:إلا|الا)(?:تلت|ثلث)/.test(frac)) {
        minute = 40;
        hour = hour === 0 ? 23 : hour - 1;
      } else if (/(?:إلا|الا)خمس/.test(frac)) {
        minute = 55;
        hour = hour === 0 ? 23 : hour - 1;
      }
    }
  }

  if (hour === null || !Number.isInteger(hour) || !Number.isInteger(minute)) return null;

  // Apply AM/PM or Arabic period adjustment (only for 1..12).
  const isAm = /(?:^|\s)(?:am|a\.m\.|الصبح|صباح[ااً]?|الفجر|فجر)(?:\s|$)/i.test(ascii);
  const isMidnightWord = /(?:^|\s)(?:بالليل|بليل|midnight)(?:\s|$)/i.test(ascii);
  const isPm = /(?:^|\s)(?:pm|p\.m\.|الضهر|الظهر|العصر|المغرب|مساء[ااً]?)(?:\s|$)/i.test(ascii) || isMidnightWord;

  if (hour >= 1 && hour <= 12) {
    if (isAm) {
      if (hour === 12) hour = 0;
    } else if (isPm) {
      if (hour === 12) {
        hour = isMidnightWord ? 0 : 12;
      } else {
        hour += 12;
      }
    }
  }

  return { hour, minute };
}

function extractTargetMemberAndLabel(
  ascii: string,
  knownMembers: readonly string[] = [],
): { targetMember?: string; label: string } {
  let targetMember: string | undefined;
  let label = "";

  const normalizedKnown = new Map<string, string>();
  for (const name of knownMembers) {
    const trimmed = name.trim();
    if (trimmed) normalizedKnown.set(trimmed.toLowerCase(), trimmed);
  }

  // 1) "صحّي <اسم>" / "wake <name>"
  const wakeAr = ascii.match(/صحّ?ي\s+([\u0600-\u06FF]+)(?=\s|$)/);
  if (wakeAr && wakeAr[1] !== "ني" && wakeAr[1] !== "نا") {
    const candidate = wakeAr[1].trim();
    if (!LABEL_ONLY_WORDS.has(candidate) && !DAY_NAMES[candidate]) {
      targetMember = candidate;
    }
  }

  // 2) "منبه لـ <اسم>" / "منبه لأحمد" / "alarm for Ahmed"
  if (!targetMember) {
    const arFor = ascii.match(/منبّ?ه\s+(?:لـ\s*|ل)([\u0600-\u06FF]+)/);
    if (arFor) {
      const candidate = arFor[1].trim();
      const withAl = `ال${candidate}`;
      if (
        !candidate.startsWith("ل") &&
        !LABEL_ONLY_WORDS.has(candidate) &&
        !LABEL_ONLY_WORDS.has(withAl)
      ) {
        targetMember = candidate;
      }
    }
  }

  if (!targetMember) {
    const enFor = ascii.match(/\b(?:alarm\s+for|wake)\s+([a-zA-Z]{2,30})\b/i);
    if (enFor) {
      const cand = enFor[1].trim();
      if (
        cand.toLowerCase() !== "me" &&
        cand.toLowerCase() !== "up" &&
        !LABEL_ONLY_WORDS.has(cand.toLowerCase())
      ) {
        targetMember = normalizedKnown.get(cand.toLowerCase()) ?? cand;
      }
    }
  }

  // 3) Check explicit knownMembers mention if still unset
  if (!targetMember && normalizedKnown.size > 0) {
    for (const [, original] of normalizedKnown) {
      if (ascii.includes(original)) {
        targetMember = original;
        break;
      }
    }
  }

  // 4) Extract label from "لل<شيء>" or "عشان <شيء>" or English "for <purpose>"
  const arPurpose = ascii.match(/(?:لل|عشان\s+)([\u0600-\u06FF]+(?:\s+[\u0600-\u06FF]+)?)/);
  if (arPurpose) {
    const raw = arPurpose[1].trim();
    label = ascii.includes(`لل${raw}`) ? `ال${raw}` : raw;
  } else if (/(?:^|\s)(?:الفجر|فجر)(?:\s|$)/.test(ascii)) {
    label = "الفجر";
  } else {
    const enPurpose = ascii.match(/\bfor\s+(?!\d)([a-zA-Z][a-zA-Z\s-]{1,40})$/i);
    if (enPurpose) {
      const cand = enPurpose[1].trim();
      if (!targetMember || cand.toLowerCase() !== targetMember.toLowerCase()) {
        label = cand;
      }
    }
  }

  const defaultLabel = /[a-zA-Z]/.test(ascii) && !/[\u0600-\u06FF]/.test(ascii)
    ? "Alarm"
    : "منبّه زاد";

  return {
    ...(targetMember ? { targetMember } : {}),
    label: cleanLabel(label, defaultLabel),
  };
}

export interface ParseClockOptions {
  knownMembers?: readonly string[];
}

export type ParseClockResult =
  | { ok: true; action: NativeClockAction }
  | { ok: false; reason: "not_clock_command" | "invalid_time" | "invalid_duration"; error: string };

/**
 * Parses a natural Arabic or English alarm/timer command into a strictly validated
 * SET_NATIVE_ALARM or SET_NATIVE_TIMER action.
 */
export function parseNaturalClockCommand(
  rawText: string,
  opts: ParseClockOptions = {},
): ParseClockResult {
  const text = String(rawText ?? "").trim();
  if (!text) {
    return { ok: false, reason: "not_clock_command", error: "الأمر فاضي." };
  }
  const ascii = toAsciiDigits(text).replace(/\s+/g, " ").trim();

  // Check timer first because "تايمر / عدّاد / timer" is unambiguous.
  if (TIMER_TRIGGER.test(ascii)) {
    const durationSeconds = parseTimerDurationSeconds(ascii);
    if (durationSeconds === null) {
      return {
        ok: false,
        reason: "invalid_duration",
        error: "مقدرتش أحدد مدة التايمر — قول المدة بالثواني أو الدقايق أو الساعات.",
      };
    }
    const label = extractTimerLabel(ascii);
    const validated = validateNativeTimerAction({ durationSeconds, label });
    if (!validated.ok) {
      return { ok: false, reason: "invalid_duration", error: validated.error };
    }
    return { ok: true, action: validated.value };
  }

  if (ALARM_TRIGGER.test(ascii)) {
    const parsedTime = parseAlarmTime(ascii);
    if (!parsedTime) {
      return {
        ok: false,
        reason: "invalid_time",
        error: "مقدرتش أحدد وقت المنبّه — قول الساعة بوضوح (مثلاً ٧ الصبح أو ٦ ونص).",
      };
    }
    const days = parseDays(ascii);
    const { targetMember, label } = extractTargetMemberAndLabel(ascii, opts.knownMembers);
    const validated = validateNativeAlarmAction({
      hour: parsedTime.hour,
      minute: parsedTime.minute,
      label,
      days,
      targetMember,
    });
    if (!validated.ok) {
      return { ok: false, reason: "invalid_time", error: validated.error };
    }
    return { ok: true, action: validated.value };
  }

  return {
    ok: false,
    reason: "not_clock_command",
    error: "ده مش أمر منبّه أو تايمر.",
  };
}

// ── Feature-Flagged Dispatch Contract Builder ───────────────────────────────────────────────

export type NativeClockDispatchResult =
  | {
    ok: true;
    action: NativeClockAction;
    methodChannel: ClockMethodChannelCall;
    fcmData: Record<string, string>;
    requiresAgentHandoff: boolean;
    targetMember?: string;
  }
  | {
    ok: false;
    reason: "flag_disabled" | "not_clock_command" | "invalid_time" | "invalid_duration";
    error: string;
  };

/**
 * Full pipeline gated behind ZAD_NATIVE_ALARM (default OFF):
 * parses + validates a natural Arabic/English clock command and builds both the
 * `zad/alarm` MethodChannel contract and the FCM data-only push payload.
 * When `targetMember` is specified, flags `requiresAgentHandoff = true` so the caller
 * routes the alarm request through `familyAgentMesh.ts` rather than firing locally.
 */
export function buildNativeClockDispatch(
  rawText: string,
  opts: ParseClockOptions & { enabled?: boolean } = {},
): NativeClockDispatchResult {
  const enabled = opts.enabled ?? nativeClockEnabled();
  if (!enabled) {
    return {
      ok: false,
      reason: "flag_disabled",
      error: "مرفوض: التحكم في منبّه وتايمر الموبايل مش مفعّل دلوقتي (ZAD_NATIVE_ALARM=0).",
    };
  }
  const parsed = parseNaturalClockCommand(rawText, opts);
  if (!parsed.ok) return parsed;

  const targetMember = parsed.action.action === SET_NATIVE_ALARM_ACTION
    ? parsed.action.targetMember
    : undefined;

  return {
    ok: true,
    action: parsed.action,
    methodChannel: toMethodChannelCall(parsed.action),
    fcmData: toFcmClockPayload(parsed.action),
    requiresAgentHandoff: Boolean(targetMember),
    ...(targetMember ? { targetMember } : {}),
  };
}
