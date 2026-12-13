// 2.10 (owner 13/12): general follow-up checks per declared condition. Pure: no I/O, no model.
// Not medical advice: no doses, no targets, no diagnosis. Every line points the person to their doctor.
// Server flag ZAD_CARE_PLANS (default off) is read by the callers, not here.

export interface CareCheckDef {
  key: string;
  everyDays: number;
  /** Plain line (Egyptian), always framed as a question for the doctor. */
  line: string;
}

export const CARE_PLANS: Readonly<Record<string, readonly CareCheckDef[]>> = {
  diabetes: [
    { key: "hba1c", everyDays: 90, line: "التحليل التراكمي: اسأل دكتورك عن ميعاده" },
    { key: "eye", everyDays: 365, line: "فحص العين: اسأل دكتورك عن ميعاده" },
    { key: "kidney_urine", everyDays: 365, line: "تحليل بول للكلى: اسأل دكتورك عن ميعاده" },
    { key: "foot", everyDays: 365, line: "فحص القدم: اسأل دكتورك عن ميعاده" },
    { key: "lipids", everyDays: 365, line: "تحليل الدهون: اسأل دكتورك عن ميعاده" },
  ],
  hypertension: [
    { key: "home_bp", everyDays: 7, line: "قياس الضغط في البيت: اسأل دكتورك كل قد إيه يناسبك" },
    { key: "kidney", everyDays: 365, line: "متابعة الكلى: اسأل دكتورك عن ميعادها" },
  ],
  cholesterol: [{ key: "lipids", everyDays: 180, line: "تحليل الدهون: اسأل دكتورك عن ميعاده" }],
  thyroid: [{ key: "tsh", everyDays: 180, line: "تحليل الغدة: اسأل دكتورك عن ميعاده" }],
  kidney: [{ key: "kidney_function", everyDays: 180, line: "وظائف الكلى: اسأل دكتورك عن ميعادها" }],
  // pregnancy: no automatic list; the brain only asks about the next visit. asthma, heart, allergy: none yet.
  pregnancy: [],
  asthma: [],
  heart: [],
  allergy: [],
};

export interface CareCheckRow {
  check_key: string;
  last_done: string | null;
}

export interface CareItem {
  condition: string;
  key: string;
  everyDays: number;
  line: string;
  lastDone: string | null;
  /** Days since last_done; null when never recorded. */
  daysSince: number | null;
  /** True when never recorded or older than everyDays. */
  due: boolean;
}

const DAY_MS = 86_400_000;

function dayNumber(iso: string): number {
  return Math.floor(Date.parse(`${iso.slice(0, 10)}T00:00:00Z`) / DAY_MS);
}

/** Catalogue entry for a key under any condition (used to validate the tool and the app's write). */
export function checkDef(key: string): { condition: string; def: CareCheckDef } | null {
  for (const [condition, list] of Object.entries(CARE_PLANS)) {
    const def = list.find((d) => d.key === key);
    if (def) return { condition, def };
  }
  return null;
}

/** Every check for the declared conditions, with its state. A key shared by two conditions appears once. */
export function careItems(conditions: readonly string[], rows: readonly CareCheckRow[], today: string): CareItem[] {
  const done = new Map(rows.map((r) => [r.check_key, r.last_done]));
  const seen = new Set<string>();
  const out: CareItem[] = [];
  const t = dayNumber(today);
  for (const condition of conditions) {
    for (const d of CARE_PLANS[condition] ?? []) {
      if (seen.has(d.key)) continue;
      seen.add(d.key);
      const last = done.get(d.key) ?? null;
      const since = last ? t - dayNumber(last) : null;
      out.push({
        condition, key: d.key, everyDays: d.everyDays, line: d.line, lastDone: last,
        daysSince: since, due: since === null || since >= d.everyDays,
      });
    }
  }
  return out;
}

/** Overdue (or never recorded) checks, oldest first; never-recorded ones last. */
export function dueChecks(conditions: readonly string[], rows: readonly CareCheckRow[], today: string): CareItem[] {
  return careItems(conditions, rows, today).filter((i) => i.due)
    .sort((a, b) => (b.daysSince ?? -1) - (a.daysSince ?? -1)).sort((a, b) => Number(a.daysSince === null) - Number(b.daysSince === null));
}

/** Short block for the chat prompt: conditions + due checks. "" when there is nothing to say. */
export function carePromptBlock(conditions: readonly string[], rows: readonly CareCheckRow[], today: string): string {
  const known = conditions.filter((c) => c in CARE_PLANS);
  if (known.length === 0) return "";
  const due = dueChecks(known, rows, today).slice(0, 3);
  const lines = [
    "\n=== متابعة صحية (اللي قاله العميل عن نفسه) ===",
    `الحالات المعلنة: ${known.join("، ")}.`,
  ];
  if (due.length) {
    lines.push("متابعات عدّى ميعادها أو مش معروف آخر مرة: " +
      due.map((d) => d.daysSince === null ? `${d.key} (مش معروف)` : `${d.key} (من ${d.daysSince} يوم)`).join("، ") + ".");
  }
  lines.push(
    "اتكلم عنها بلطف لما الكلام يجيبها، مرة واحدة مش في كل رد. لو آخر مرة مش معروفة اسأل سؤال واحد («آخر تراكمي كان إمتى؟») ولما يرد سجّله بـrecord_care_check. " +
      "ماتشخّصش، ماتقولش جرعة ولا رقم مستهدف، وكل نصيحة تبقى «اسأل دكتورك». الكلام ده كله ليه هو بس.",
  );
  return lines.join("\n");
}

/** One overdue check as a morning card (title/body) for the nightly path. */
export function careNudge(due: readonly CareItem[]): { title: string; body: string } | null {
  const first = due[0];
  if (!first) return null;
  return { title: "متابعة صحية", body: `${first.line}. لو عملتها قولّي وأسجّلها.` };
}
