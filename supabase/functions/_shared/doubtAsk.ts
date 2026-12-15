export type Oddity = {
  key: string;
  kind: "money" | "stock" | "dose" | "schedule";
  label: string;
  expected: number;
  actual: number;
};

export type Ask = {
  key: string;
  question: string;
  options: string[];
} | null;

export function doubtAsk(odds: Oddity[], askedKeys: string[]): Ask {
  const askedSet = new Set(askedKeys);

  const eligible: { oddity: Oddity; gap: number }[] = [];

  for (const odd of odds) {
    if (askedSet.has(odd.key)) continue;
    const label = odd.label.trim();
    if (label === "") continue;
    if (odd.expected <= 0) continue;

    const gap = Math.abs(odd.actual - odd.expected) / odd.expected;
    if (gap < 0.3) continue;

    eligible.push({ oddity: odd, gap });
  }

  if (eligible.length === 0) {
    return null;
  }

  eligible.sort((a, b) => {
    if (b.gap !== a.gap) {
      return b.gap - a.gap;
    }
    return a.oddity.key.localeCompare(b.oddity.key);
  });

  const best = eligible[0].oddity;
  const label = best.label.trim();
  const actualRound = Math.round(best.actual);
  const expectedRound = Math.round(best.expected);

  switch (best.kind) {
    case "money":
      return {
        key: best.key,
        question: `«${label}» صرفها ${actualRound} بدل حوالي ${expectedRound}. حصل حاجة؟`,
        options: ["أيوه، مصروف مرة واحدة", "لأ، غلط في التسجيل", "متسألنيش تاني"],
      };
    case "stock":
      return {
        key: best.key,
        question: `«${label}» خلص أسرع من المعتاد. حد بيستعمله أكتر؟`,
        options: ["أيوه", "لأ، اتكب أو باظ", "متسألنيش تاني"],
      };
    case "dose":
      return {
        key: best.key,
        question: `جرعة «${label}» مش ماشية زي الجدول. نغيّر المعاد؟`,
        options: ["أيوه نغيّره", "لأ، نسيت بس", "متسألنيش تاني"],
      };
    case "schedule":
      return {
        key: best.key,
        question: `«${label}» بيتأجل كتير. نشوف له وقت أنسب؟`,
        options: ["أيوه", "لأ", "متسألنيش تاني"],
      };
  }
}
