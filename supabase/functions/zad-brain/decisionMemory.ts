// decisionMemory.ts — خطة ٣.١٠: «معايا مبلغ أشتري دهب؟» ترد من قرارات العميل السابقة ونتايجها، ومعاها تجارب
// مجهولة من الجمهور بس لو ٣ بيوت مختلفة على الأقل (الأرضية في SQL: zad_crowd_decision_outcomes، نفس CROWD_MIN_HOMES).
// الجمهور نسب بس: مفيش أسماء ولا مبالغ ولا بيت بعينه، ومن اتحفّظ من المشاركة أو قاصر عمره ماتعدّ.

import { CROWD_MIN_HOMES } from "./crowdFloor.ts";

export const DECISION_KINDS = ["gold", "invest", "save", "other"] as const;
export type DecisionKind = typeof DECISION_KINDS[number];
export type DecisionResult = "gained" | "lost" | "neutral";

export interface OwnDecision {
  label: string;
  decided_at: string;
  one_time_cost: number | null;
  result: DecisionResult | null;
  result_value: number | null;
}
export interface CrowdOutcomes { homes: number; gained: number; lost: number; neutral: number }

const RESULT_AR: Record<DecisionResult, string> = { gained: "كسب", lost: "خسر", neutral: "ماتغيّرش" };

/** سطر الجمهور، أو null تحت الأرضية (حتى لو الـSQL رجّع حاجة: دفاع تاني). */
export function crowdLine(kind: DecisionKind, c: CrowdOutcomes | null): string | null {
  if (!c || c.homes < CROWD_MIN_HOMES) return null;
  const pct = (n: number) => Math.round((n / c.homes) * 100);
  return `من تجارب ${c.homes} بيوت (مجهولة) في قرارات «${kind}»: ${pct(c.gained)}٪ كسبوا، ${pct(c.lost)}٪ خسروا، ${pct(c.neutral)}٪ ماتغيّرش.`;
}

/** اللي بيرجع للموديل: قرارات العميل نفسه + المتاح + سطر الجمهور (لو فيه). */
export function decisionExperience(
  kind: DecisionKind,
  own: OwnDecision[],
  available: number | null,
  crowd: CrowdOutcomes | null,
) {
  return {
    kind,
    available,
    own: own.map((d) => ({
      label: d.label, on: String(d.decided_at).slice(0, 10), amount: d.one_time_cost,
      result: d.result ? RESULT_AR[d.result] : null, result_value: d.result_value,
    })),
    crowd_line: crowdLine(kind, crowd),
    crowd_source: crowdLine(kind, crowd) ? "تجميع مجهول من بيوت زاد اللي وافقت على المشاركة" : null,
  };
}
