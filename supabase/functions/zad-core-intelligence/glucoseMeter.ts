// بند ٥٠: قراية شاشة جهاز السكر من صورة.
//   - بيانات صحية (قرار المالك ٢٠٢٦-١٢-٠٦): Groq (ZDR) هو الأساسي، والمدفوع لو متحط له أولوية، ومابتروحش لمسبح
//     جيميناي المجاني أبداً (visionLanes.ts). لو مفيش حارة قدرت تقرا: reading=null والمريض يكتب الرقم بإيده (HTTP 200).
//   - الموديل بينقل اللي على الشاشة بس، والرد أرقام ووحدة ووقت — مفيش أي كلام موديل بيوصل للمريض.
//   - مفيش حاجة بتتحفظ ولا بتنبّه من هنا: التطبيق بيعرض القراية والمريض هو اللي يأكد.
//   - مابتتسجلش في agent_logs.

export const METER_PROMPT = "You read the screen of a blood glucose meter in a photo. TRANSCRIBE ONLY what the screen shows. " +
  "`value` = the main glucose number, or null. `unit` = \"mg/dL\" or \"mmol/L\" ONLY if printed on the screen or the meter, else null. " +
  "`time` = HH:MM 24-hour ONLY if shown on the screen, else null. `legible` = false when the number is blurred, cut, glared " +
  "or you are not certain of every digit. The digits are often seven-segment LCD: read each segment carefully. " +
  "A screen showing HI, LO or an error code has no number: value null. Never guess, never explain, never advise. " +
  "Return ONLY JSON: {\"value\":null,\"unit\":null,\"time\":null,\"legible\":false}";

export interface MeterReading {
  value: number;
  unit: "mg_dl" | "mmol_l" | null;
  time: string | null;
}

const ARABIC_DIGITS = "٠١٢٣٤٥٦٧٨٩";

/** 120, "120", "7,2", "٧٫٢" -> number; anything else (HI, LO, Err) -> null. */
function meterNumber(v: unknown): number | null {
  if (typeof v === "number") return v;
  if (typeof v !== "string") return null;
  const t = v.trim().replace(/[٠-٩]/g, (d) => String(ARABIC_DIGITS.indexOf(d))).replace(/[,٫](?=\d$)/, ".");
  return /^\d+(\.\d+)?$/.test(t) ? Number(t) : null;
}

export function normalizeMeterReading(raw: unknown): MeterReading | null {
  const r = (raw && typeof raw === "object" ? raw : {}) as Record<string, unknown>;
  // Only an explicit "not legible" refuses; a model that leaves the flag out but gave a number is still confirmed by the patient.
  if (r.legible === false || r.legible === "false") return null;
  const value = meterNumber(r.value);
  if (value === null || !Number.isFinite(value) || value <= 0 || value > 1500) return null;
  const u = typeof r.unit === "string" ? r.unit.toLowerCase().replace(/[\s_]/g, "") : "";
  const time = typeof r.time === "string" && /^([01]\d|2[0-3]):[0-5]\d$/.test(r.time) ? r.time : null;
  return { value, unit: u.startsWith("mg") ? "mg_dl" : u.startsWith("mmol") ? "mmol_l" : null, time };
}

export async function readGlucoseMeter(opts: {
  vision: () => Promise<string | null>;
}): Promise<{ reading: MeterReading | null; reason: "manual_only" | "unclear" | null }> {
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
