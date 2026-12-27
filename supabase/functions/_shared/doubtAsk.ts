export type Oddity = {
  key: string;
  kind: "money" | "stock" | "dose" | "schedule";
  label: string;
  expected: number;
  actual: number;
};

export type Ask =
  | { key: string; question: string; options: string[] }
  | null;

/**
 * Returns a single polite question for the most significant oddity,
 * or null if none qualify.
 */
export function doubtAsk(odds: Oddity[], askedKeys: string[]): Ask {
  // filter according to rules
  const candidates = odds.filter((o) => {
    if (askedKeys.includes(o.key)) return false;
    if (!o.label.trim()) return false;
    if (o.expected <= 0) return false;
    const gap = Math.abs(o.actual - o.expected) / o.expected;
    return gap >= 0.3;
  });

  if (candidates.length === 0) return null;

  // compute gap and sort
  const withGap = candidates.map((o) => ({
    odd: o,
    gap: Math.abs(o.actual - o.expected) / o.expected,
  }));

  withGap.sort((a, b) => {
    if (b.gap !== a.gap) return b.gap - a.gap; // descending gap
    return a.odd.key.localeCompare(b.odd.key); // asc key
  });

  const { odd } = withGap[0];
  const actualInt = Math.round(odd.actual);
  const expectedInt = Math.round(odd.expected);
  const label = odd.label.trim();

  let question: string;
  let options: string[];

  switch (odd.kind) {
    case "money":
      question = `«${label}» صرفها ${actualInt} بدل حوالي ${expectedInt}. حصل حاجة؟`;
      options = [
        "أيوه، مصروف مرة واحدة",
        "لأ، غلط في التسجيل",
        "متسألنيش تاني",
      ];
      break;
    case "stock":
      question = `«${label}» خلص أسرع من المعتاد. حد بيستعمله أكتر؟`;
      options = ["أيوه", "لأ، اتكب أو باظ", "متسألنيش تاني"];
      break;
    case "dose":
      question = `جرعة «${label}» مش ماشية زي الجدول. نغيّر المعاد؟`;
      options = ["أيوه نغيّره", "لأ، نسيت بس", "متسألنيش تاني"];
      break;
    case "schedule":
      question = `«${label}» بيتأجل كتير. نشوف له وقت أنسب؟`;
      options = ["أيوه", "لأ", "متسألنيش تاني"];
      break;
    default:
      return null;
  }

  return { key: odd.key, question, options };
}
