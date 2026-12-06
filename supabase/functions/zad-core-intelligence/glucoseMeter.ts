// بند ٥٠: قراية شاشة جهاز السكر من صورة.
//   - بيانات صحية: مفتاح مدفوع بس. من غيره الصورة ماتتبعتش لأي موديل والمريض يكتب الرقم بإيده.
//     (صور الصحة مابتعديش على Groq أبداً، visionLanes.ts، والمجاني بعد المدفوع مقفول في keyPool.ts.)
//   - الموديل بينقل اللي على الشاشة بس، والرد أرقام ووحدة ووقت — مفيش أي كلام موديل بيوصل للمريض.
//   - مفيش حاجة بتتحفظ ولا بتنبّه من هنا: التطبيق بيعرض القراية والمريض هو اللي يأكد.
//   - مابتتسجلش في agent_logs.

export const METER_PROMPT = "You read the screen of a blood glucose meter in a photo. TRANSCRIBE ONLY what the screen shows. " +
  "`value` = the main glucose number, or null. `unit` = \"mg/dL\" or \"mmol/L\" ONLY if printed on the screen or the meter, else null. " +
  "`time` = HH:MM 24-hour ONLY if shown on the screen, else null. `legible` = false when the number is blurred, cut, glared " +
  "or you are not certain of every digit. Never guess, never explain, never advise. " +
  "Return ONLY JSON: {\"value\":null,\"unit\":null,\"time\":null,\"legible\":false}";

export interface MeterReading {
  value: number;
  unit: "mg_dl" | "mmol_l" | null;
  time: string | null;
}

export function normalizeMeterReading(raw: unknown): MeterReading | null {
  const r = (raw && typeof raw === "object" ? raw : {}) as Record<string, unknown>;
  if (r.legible !== true) return null;
  const value = typeof r.value === "number" ? r.value : null;
  if (value === null || !Number.isFinite(value) || value <= 0 || value > 1500) return null;
  const u = typeof r.unit === "string" ? r.unit.toLowerCase().replace(/\s/g, "") : "";
  const time = typeof r.time === "string" && /^([01]\d|2[0-3]):[0-5]\d$/.test(r.time) ? r.time : null;
  return { value, unit: u === "mg/dl" ? "mg_dl" : u === "mmol/l" ? "mmol_l" : null, time };
}

export async function readGlucoseMeter(opts: {
  paid: boolean;
  vision: () => Promise<string | null>;
}): Promise<{ reading: MeterReading | null; reason: "manual_only" | "unclear" | null }> {
  if (!opts.paid) return { reading: null, reason: "manual_only" };
  const answer = await opts.vision();
  const json = answer?.match(/\{[\s\S]*\}/)?.[0];
  if (!json) return { reading: null, reason: "unclear" };
  try {
    const reading = normalizeMeterReading(JSON.parse(json));
    return { reading, reason: reading ? null : "unclear" };
  } catch {
    return { reading: null, reason: "unclear" };
  }
}
