// 5.12: أداة تسجيل قراءة السكر وسياق الوجبة من الشات/البوت عبر الباب الواحد (zad_commit_intent).
// القواعد الصارمة:
// - تسجيل القراءة وسياق الوجبة فقط — ممنوع اقتراح أو تعديل جرعة أنسولين/دواء أو تشخيص أو أرقام مستهدفة.
// - للبالغ لنفسه فقط (منع حسابات الأطفال ومنع الكتابة نيابة عن شخص تاني).
// - ممنوع تسجيل قيم صحية أو بيانات تعريف شخصية في اللوج أو agent_actions.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import type { ToolDef } from "./callModel.ts";
import { isMinorAccount } from "../_shared/minor.ts";
import { guardGlucose, mentionsGlucose } from "../_shared/or/glucoseGuard.ts";
import { recordAction, type AuditScope } from "./audit.ts";
import { commitIntent, type IntentKind } from "./commitIntent.ts";
import { normalizeForPerson } from "./shared.ts";
import { isChildSnapshot, type RunContext, type Validation } from "./validators.ts";

export const LOG_GLUCOSE_TOOL_NAME = "log_glucose_reading";

export const GLUCOSE_UNITS = ["mg_dl", "mmol_l"] as const;
export type GlucoseUnit = typeof GLUCOSE_UNITS[number];

export const GLUCOSE_MEAL_CONTEXTS = [
  "fasting",
  "before_meal",
  "after_meal",
  "bedtime",
  "other",
] as const;
export type GlucoseMealContext = typeof GLUCOSE_MEAL_CONTEXTS[number];

const CONTEXT_LABEL_AR: Record<GlucoseMealContext, string> = {
  fasting: "صايم",
  before_meal: "قبل الأكل",
  after_meal: "بعد الأكل",
  bedtime: "قبل النوم",
  other: "عشوائي",
};

const UNIT_LABEL: Record<GlucoseUnit, string> = {
  mg_dl: "mg/dL",
  mmol_l: "mmol/L",
};

export const LOG_GLUCOSE_TOOL: ToolDef = {
  name: LOG_GLUCOSE_TOOL_NAME,
  description:
    "سجّل قراءة سكر الدم وسياق الوجبة فقط من كلام العميل نفسه عبر الباب الواحد. " +
    "ممنوع تماماً اقتراح أو تعديل جرعة أنسولين أو دواء، وممنوع التشخيص أو تحديد أرقام مستهدفة أو منع أكل. " +
    "لحساب العميل البالغ لنفسه فقط — ممنوع لحساب طفل أو نيابة عن شخص تاني.",
  input_schema: {
    type: "object",
    properties: {
      value: { type: "number", description: "رقم قراءة السكر زي ما العميل قاله" },
      unit: {
        type: "string",
        enum: [...GLUCOSE_UNITS],
        description: "وحدة القياس: mg_dl (مثل ١٢٠) أو mmol_l (مثل ٦٫٥)",
      },
      meal_context: {
        type: "string",
        enum: [...GLUCOSE_MEAL_CONTEXTS],
        description: "سياق الوجبة: fasting صايم، before_meal قبل الأكل، after_meal بعد الأكل، bedtime قبل النوم، other عشوائي",
      },
      measured_at: {
        type: "string",
        description: "وقت القياس بصيغة ISO 8601 (اختياري — الافتراضي دلوقتي)",
      },
      note: {
        type: "string",
        description: "ملاحظة قصيرة عن القياس من كلام العميل (اختياري، حتى ٢٠٠ حرف، بدون جرعات أو تشخيص)",
      },
      for_person: {
        type: "string",
        description: "اتركه فاضي أو «أنا» — التسجيل متاح لصاحب الحساب نفسه فقط",
      },
      confirm_unusual: {
        type: "boolean",
        description: "true بس بعد ما العميل يأكد قيمة غير معتادة",
      },
    },
    required: ["value"],
  },
};

export function normalizeGlucoseUnit(raw: unknown): GlucoseUnit | null {
  if (raw === undefined || raw === null || String(raw).trim() === "") return null;
  const s = String(raw).trim().toLowerCase().replace(/[\s/-]+/g, "_");
  if (s === "mg_dl" || s === "mgdl" || s === "mg") return "mg_dl";
  if (s === "mmol_l" || s === "mmoll" || s === "mmol") return "mmol_l";
  return null;
}

export function normalizeMealContext(raw: unknown): GlucoseMealContext | null {
  if (raw === undefined || raw === null || String(raw).trim() === "") return "other";
  const s = String(raw).trim().toLowerCase().replace(/[\s-]+/g, "_");
  if ((GLUCOSE_MEAL_CONTEXTS as readonly string[]).includes(s)) return s as GlucoseMealContext;
  if (/^(صايم|صائم|fast|on_empty)$/.test(s)) return "fasting";
  if (/^(قبل_الاكل|قبل_الأكل|قبل_الطعام|pre_meal|premeal)$/.test(s)) return "before_meal";
  if (/^(بعد_الاكل|بعد_الأكل|بعد_الطعام|post_meal|postmeal|فاطر)$/.test(s)) return "after_meal";
  if (/^(قبل_النوم|نوم|bed|sleep)$/.test(s)) return "bedtime";
  if (/^(عشوائي|عشوائى|اخر|آخر|عام|random|general)$/.test(s)) return "other";
  return null;
}

export interface ParsedGlucoseInput {
  value: number;
  unit: GlucoseUnit;
  mealContext: GlucoseMealContext;
  measuredAt: string;
  note: string | null;
  confirmUnusual: boolean;
}

const DOSE_OR_DIAGNOSIS_HINT = /انسولين|جرعه|جرعة|وحدة|وحدات|تشخيص|مصاب ب|insulin|dose|units|diagnos/i;

export function parseGlucoseToolInput(
  input: Record<string, unknown> | null | undefined,
  snap: unknown,
  ctx: Pick<RunContext, "userId">,
  nowMs = Date.now(),
): { ok: true; data: ParsedGlucoseInput } | { ok: false; reason: string } {
  if (isChildSnapshot(snap)) {
    return { ok: false, reason: "حساب الطفل مايقدرش يسجّل قراءات السكر من هنا — ولي الأمر يدير الإعدادات من حسابه" };
  }

  const rawForUser = typeof input?.for_user === "string" ? input.for_user.trim() : "";
  if (rawForUser && rawForUser !== ctx.userId) {
    return { ok: false, reason: "تسجيل السكر متاح لحسابك الشخصي فقط — مش مسموح الكتابة لحد تاني" };
  }
  const forPerson = normalizeForPerson(input?.for_person);
  if (forPerson !== null) {
    return { ok: false, reason: "تسجيل السكر متاح لنفسك فقط — ماينفعش تسجل قراءة لحد تاني من هنا" };
  }

  const rawVal = input?.value;
  const value = typeof rawVal === "number" ? rawVal : Number(rawVal);
  if (!Number.isFinite(value) || value <= 0) {
    return { ok: false, reason: "قيمة السكر لازم تكون رقم موجب أكبر من صفر" };
  }

  let unit: GlucoseUnit | null = null;
  if (input?.unit !== undefined && input?.unit !== null && String(input.unit).trim() !== "") {
    unit = normalizeGlucoseUnit(input.unit);
    if (!unit) {
      return { ok: false, reason: "الوحدة لازم تكون mg_dl أو mmol_l" };
    }
  } else if (value >= 40) {
    unit = "mg_dl";
  } else {
    return { ok: false, reason: "حدّد وحدة القياس (mg_dl أو mmol_l) مع الرقم ده" };
  }

  const maxAllowed = unit === "mmol_l" ? 85 : 1500;
  if (value > maxAllowed) {
    return { ok: false, reason: `قيمة السكر بوحدة ${UNIT_LABEL[unit]} بره الحدود المنطقية (أقصى حد ${maxAllowed})` };
  }

  const rawCtx = input?.meal_context ?? input?.context;
  const mealContext = normalizeMealContext(rawCtx);
  if (!mealContext) {
    return { ok: false, reason: "سياق الوجبة لازم يكون fasting أو before_meal أو after_meal أو bedtime أو other" };
  }

  let measuredAt = new Date(nowMs).toISOString();
  if (input?.measured_at !== undefined && input?.measured_at !== null && String(input.measured_at).trim() !== "") {
    const t = Date.parse(String(input.measured_at).trim());
    if (!Number.isFinite(t)) {
      return { ok: false, reason: "وقت القياس (measured_at) لازم يكون بصيغة ISO 8601 صحيحة" };
    }
    if (t > nowMs + 10 * 60_000) {
      return { ok: false, reason: "وقت القياس ماينفعش يكون في المستقبل" };
    }
    if (t < nowMs - 365 * 86_400_000) {
      return { ok: false, reason: "وقت القياس قديم أوي (أكتر من سنة)" };
    }
    measuredAt = new Date(t).toISOString();
  }

  let note: string | null = null;
  if (input?.note !== undefined && input?.note !== null && String(input.note).trim() !== "") {
    const clean = String(input.note).replace(/[\u0000-\u001f\u007f]/g, " ").replace(/\s+/g, " ").trim();
    if (clean.length > 200) {
      return { ok: false, reason: "الملاحظة أطول من ٢٠٠ حرف" };
    }
    if (DOSE_OR_DIAGNOSIS_HINT.test(clean) || mentionsGlucose(clean) && guardGlucose(clean, clean, true).removed.length > 0) {
      return { ok: false, reason: "الملاحظة فيها كلام عن جرعة أو تشخيص — سجّل القراءة وسياق الوجبة بس" };
    }
    note = clean;
  }

  return {
    ok: true,
    data: {
      value: Math.round(value * 10) / 10,
      unit,
      mealContext,
      measuredAt,
      note,
      confirmUnusual: input?.confirm_unusual === true,
    },
  };
}

/** مدقق صافي لـ validators.ts — بدون أي I/O أو تسريب قيم. */
export function validateLogGlucoseReading(
  input: Record<string, unknown> | null | undefined,
  snap: unknown,
  ctx: RunContext,
): Validation {
  if ((ctx.counts[LOG_GLUCOSE_TOOL_NAME] ?? 0) >= 3) {
    return { ok: false, reason: "٣ قراءات سكر بالكتير في المرة" };
  }
  const parsed = parseGlucoseToolInput(input, snap, ctx);
  return parsed.ok ? { ok: true } : { ok: false, reason: parsed.reason };
}

function mapDoorRefusal(reason: string): string {
  switch (reason) {
    case "glucose_off":
      return "مرفوض: متابعة السكر مقفولة في حسابك — فعّلها الأول من شاشة السكر في الصيدلية.";
    case "unit_required":
      return "مرفوض: لسه ما اخترتش وحدة القياس (mg/dL أو mmol/L) في إعدادات السكر.";
    case "unit_mismatch":
      return "مرفوض: وحدة القياس دي مختلفة عن الوحدة المتسجلة في إعداداتك.";
    case "unusual_value":
      return "مرفوض: الرقم ده بره المدى المعتاد — اسأل العميل يتأكد من الرقم والوحدة قبل التسجيل بـ confirm_unusual=true.";
    case "future_time":
      return "مرفوض: وقت القياس في المستقبل — عدّل الوقت وحاول تاني.";
    case "bad_value":
    case "bad_shape":
      return "مرفوض: قيمة أو شكل القياس مش مظبوط — راجع الرقم والوحدة.";
    case "guardian_required":
    case "not_allowed":
      return "مرفوض: مش مسموح تسجّل القراءة دي من الحساب ده.";
    default:
      return "مرفوض: مقدرتش أسجّل قراءة السكر دلوقتي.";
  }
}

/**
 * منفّذ الأداة عبر الباب الواحد (zad_commit_intent => health.reading_added).
 * يسجل القراءة وسياق الوجبة فقط، بدون أي اقتراح جرعة أو تشخيص أو لوج قيم صحية.
 */
export async function execLogGlucoseReading(
  sb: SupabaseClient,
  userId: string,
  input: Record<string, unknown> | null | undefined,
  snap: unknown,
  ctx: RunContext,
  scope: AuditScope,
  nowMs = Date.now(),
): Promise<string> {
  if (isChildSnapshot(snap) || await isMinorAccount(sb, userId)) {
    return "مرفوض: ده حساب طفل — تسجيل السكر متاح للبالغ لنفسه فقط، وولي الأمر يدير إعدادات الطفل من حسابه.";
  }

  const parsed = parseGlucoseToolInput(input, snap, { userId }, nowMs);
  if (!parsed.ok) {
    return `مرفوض: ${parsed.reason}.`;
  }

  const { value, unit, mealContext, measuredAt, note, confirmUnusual } = parsed.data;
  const readingId = crypto.randomUUID();
  const payload: Record<string, unknown> = {
    item_id: readingId,
    value,
    unit,
    measured_at: measuredAt,
    context: mealContext,
    source: "manual",
    ...(note ? { note } : {}),
    ...(confirmUnusual ? { confirm_unusual: true } : {}),
  };

  // مفتاح التكرار بيتحسب بـ sha بدون تخزين القيمة في سجل التدقيق
  const result = await commitIntent(
    sb,
    userId,
    scope,
    LOG_GLUCOSE_TOOL_NAME,
    { unit, meal_context: mealContext, measured_at: measuredAt, value },
    "health.reading_added" as unknown as IntentKind,
    payload,
  );

  if (!result.ok) {
    return mapDoorRefusal(result.reason);
  }

  if (!result.duplicate) {
    ctx.mutationCount++;
    ctx.mutations.push({
      tool: LOG_GLUCOSE_TOOL_NAME,
      old: null,
      new: { unit, meal_context: mealContext },
    });
    // تدقيق بدون أي قيم صحية أو ملاحظات حساسة
    await recordAction(sb, userId, scope, {
      tool: LOG_GLUCOSE_TOOL_NAME,
      input: { unit, meal_context: mealContext },
      table: null,
      targetId: result.rowId ?? readingId,
      previous: null,
      next: { unit, meal_context: mealContext },
      summary: `تسجيل قراءة سكر (${CONTEXT_LABEL_AR[mealContext]})`,
    });
  }

  const rawReply = `اتسجلت قراءة السكر (${value} ${UNIT_LABEL[unit]} — ${CONTEXT_LABEL_AR[mealContext]}).`;
  const guardUserContext = [String(ctx.said ?? ""), String(value)].filter(Boolean).join(" ");
  return guardGlucose(rawReply, guardUserContext, true).text;
}
