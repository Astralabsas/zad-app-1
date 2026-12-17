// medicineScan.ts — قراية علبة دوا وروشتة بالمكتوب بس (طلب المالك ٢٠٢٦-١٢-٠٦).
//
// تعريف مش توصية: الاسم والتركيز والشكل زي ما هما مطبوعين. الموديل مايخمنش، ولا بيقترح بديل ولا جرعة.
// «بتُستعمل في إيه» بتتقبل بس لو مكتوبة على النشرة/العبوة، وإلا null. نقي: مفيش شبكة، فبيتختبر.
// الصورة مابتتخزنش، والنص المستخرج مابيتكتبش في أي لوج (index.ts بينادي الرؤية من غير logged()).

import { marketSentence } from "./visionPrompts.ts";

export interface IdentifiedMedicine {
  name: string;
  strength: string | null;
  form: string | null;
  active_ingredient: string | null;
  /** من النشرة/العبوة بس. null = مش مكتوبة. */
  indication: string | null;
}

export interface PrescriptionLine {
  /** null لما السطر مش واضح: الشاشة بتقول «مش واضح، اسأل الصيدلي». */
  drug: string | null;
  strength: string | null;
  quantity: string | null;
  legible: boolean;
}

const NO_GUESS =
  "Read ONLY what is printed or written in the image. NEVER guess, complete, correct or infer a name, strength, " +
  "quantity or use from what is usual or from the brand. NEVER suggest an alternative, a dose, a schedule or advice. " +
  "If a field is not clearly readable, use null. Return ONLY a JSON object, no markdown.";

export function identifyPrompt(country: string | null | undefined): string {
  return "You are a medicine-box reader for ZAD, a family app for Arab families. " + marketSentence(country) +
    "Extract from the box, blister or leaflet: `name` (trade name exactly as printed), `strength` (e.g. '500 mg', as printed), " +
    "`form` (tablet, syrup, cream... as printed), `active_ingredient` (as printed), and `indication` = what it is for, " +
    "ONLY if that sentence is literally printed on the box or leaflet in the image, else null. " + NO_GUESS +
    ' {"name":"","strength":null,"form":null,"active_ingredient":null,"indication":null}';
}

export function prescriptionPrompt(country: string | null | undefined): string {
  return "You are a prescription (روشتة) reader for ZAD, a family app for Arab families. " + marketSentence(country) +
    "List every medicine line exactly as written: `drug` (name as written), `strength` (as written), " +
    "`quantity` (as written, e.g. '1 box', '٢ علبة'). Do NOT return the patient's name, the doctor's name, the clinic or any date. " +
    "If a line is hard to read, return it with `legible`: false and drug null instead of guessing. " + NO_GUESS +
    ' {"lines":[{"drug":"","strength":null,"quantity":null,"legible":true}]}';
}

const NULL_WORDS = new Set(["null", "undefined", "none", "n/a", "na"]);

const clean = (v: unknown, max: number): string | null => {
  if (typeof v !== "string") return null;
  const t = v.replace(/\s+/g, " ").trim().slice(0, max);
  return t.length > 0 && !NULL_WORDS.has(t.toLowerCase()) ? t : null;
};

const cleanQty = (v: unknown, max: number): string | null => {
  if (typeof v === "number" && Number.isFinite(v) && v > 0) {
    return String(v).slice(0, max);
  }
  return clean(v, max);
};

function parseObj(text: string): Record<string, unknown> | null {
  try {
    const v = JSON.parse(text);
    return v && typeof v === "object" && !Array.isArray(v)
      ? v as Record<string, unknown>
      : null;
  } catch {
    return null;
  }
}

function jsonObject(raw: string | null | undefined): Record<string, unknown> | null {
  const s = String(raw ?? "").trim();
  if (!s) return null;
  const unfenced = s.replace(/^```(?:json)?\s*/i, "").replace(/\s*```$/i, "").trim();
  const direct = parseObj(unfenced);
  if (direct) return direct;
  // Scan balanced {...} blocks so prose with extra braces after the JSON doesn't break parsing.
  for (let i = 0; i < s.length; i++) {
    if (s[i] !== "{") continue;
    let depth = 0;
    let inStr = false;
    let esc = false;
    for (let j = i; j < s.length; j++) {
      const ch = s[j];
      if (esc) {
        esc = false;
        continue;
      }
      if (ch === "\\" && inStr) {
        esc = true;
        continue;
      }
      if (ch === '"') {
        inStr = !inStr;
        continue;
      }
      if (inStr) continue;
      if (ch === "{") depth++;
      else if (ch === "}" && --depth === 0) {
        const parsed = parseObj(s.slice(i, j + 1));
        if (parsed) return parsed;
        break;
      }
    }
  }
  return null;
}

export function parseIdentified(raw: string | null | undefined): IdentifiedMedicine | null {
  const o = jsonObject(raw);
  if (!o) return null;
  const med = (o.medicine && typeof o.medicine === "object" && !Array.isArray(o.medicine)
    ? o.medicine
    : o) as Record<string, unknown>;
  const name = clean(med.name, 80);
  if (!name) return null;
  return {
    name,
    strength: clean(med.strength, 40),
    form: clean(med.form, 40),
    active_ingredient: clean(med.active_ingredient, 80),
    indication: clean(med.indication, 240),
  };
}

export function parsePrescription(raw: string | null | undefined): PrescriptionLine[] | null {
  const o = jsonObject(raw);
  if (!o || !Array.isArray(o.lines)) return null;
  const out: PrescriptionLine[] = [];
  for (const l of o.lines.slice(0, 30)) {
    if (!l || typeof l !== "object") continue;
    const r = l as Record<string, unknown>;
    const drug = clean(r.drug, 80);
    const legible = r.legible !== false && r.legible !== "false" && drug !== null;
    out.push({
      drug: legible ? drug : null,
      strength: legible ? clean(r.strength, 40) : null,
      quantity: legible ? cleanQty(r.quantity, 40) : null,
      legible,
    });
  }
  return out;
}

/** المسح رجع فاضي (للعدّاد). */
export const prescriptionEmpty = (lines: PrescriptionLine[] | null): boolean =>
  !lines || !lines.some((l) => l.legible);
