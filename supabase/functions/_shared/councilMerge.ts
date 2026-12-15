export type Wish = { memberId: string; option: string; score: number; veto: boolean }; // score -1..1
export type Verdict = { option: string; total: number; unhappy: string[] } | null;

export function councilMerge(
  options: string[],
  wishes: Wish[],
  weights: Record<string, number>,
): Verdict {
  if (options.length === 0) {
    return null;
  }

  const optionSet = new Set(options);
  const validWishes = wishes.filter((w) => optionSet.has(w.option));

  // Options vetoed by anyone are out
  const vetoedOptions = new Set<string>();
  for (const w of validWishes) {
    if (w.veto) {
      vetoedOptions.add(w.option);
    }
  }

  // Deduplicate options while preserving order
  const nonVetoedOptions = Array.from(new Set(options)).filter(
    (opt) => !vetoedOptions.has(opt),
  );

  if (nonVetoedOptions.length === 0) {
    return null;
  }

  // Members who sent any valid wish
  const activeMembers = Array.from(new Set(validWishes.map((w) => w.memberId)));

  const clamp = (score: number): number => {
    if (score < -1) return -1;
    if (score > 1) return 1;
    return score;
  };

  const getWeight = (memberId: string): number => {
    const w = weights[memberId];
    if (w === undefined || Number.isNaN(w)) return 1;
    if (w < 0) return 0;
    return w;
  };

  const round3 = (n: number): number => {
    const r = Math.round(n * 1000) / 1000;
    return r === 0 ? 0 : r;
  };

  const wishesByOption = new Map<string, Wish[]>();
  for (const opt of nonVetoedOptions) {
    wishesByOption.set(opt, []);
  }
  for (const w of validWishes) {
    if (!vetoedOptions.has(w.option)) {
      wishesByOption.get(w.option)?.push(w);
    }
  }

  type OptionEval = {
    option: string;
    total: number;
    minScore: number;
    unhappy: string[];
  };

  const evaluated: OptionEval[] = [];

  for (const opt of nonVetoedOptions) {
    const optWishes = wishesByOption.get(opt) ?? [];
    const memberScores = new Map<string, number>();
    let rawTotal = 0;

    for (const w of optWishes) {
      const score = clamp(w.score);
      const weight = getWeight(w.memberId);
      rawTotal += weight * score;
      memberScores.set(w.memberId, score);
    }

    const total = round3(rawTotal);

    let minScore = 0;
    if (activeMembers.length > 0) {
      minScore = Math.min(
        ...activeMembers.map((m) => memberScores.get(m) ?? 0),
      );
    }

    const unhappy = Array.from(memberScores.entries())
      .filter(([_, score]) => score < 0)
      .map(([memberId]) => memberId)
      .sort((a, b) => a.localeCompare(b));

    evaluated.push({
      option: opt,
      total,
      minScore,
      unhappy,
    });
  }

  const bestTotal = Math.max(...evaluated.map((e) => e.total));

  // Candidates whose totals are within 0.1 of the best total
  const candidates = evaluated.filter(
    (e) => round3(bestTotal - e.total) <= 0.1,
  );

  candidates.sort((a, b) => {
    const scoreDiff = b.minScore - a.minScore;
    if (Math.abs(scoreDiff) > 1e-9) {
      return scoreDiff;
    }
    const totalDiff = b.total - a.total;
    if (Math.abs(totalDiff) > 1e-9) {
      return totalDiff;
    }
    return a.option.localeCompare(b.option);
  });

  const winner = candidates[0];
  return {
    option: winner.option,
    total: winner.total,
    unhappy: winner.unhappy,
  };
}
