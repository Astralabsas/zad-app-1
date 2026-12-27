export type Wish = {
  memberId: string;
  option: string;
  score: number; // -1..1
  veto: boolean;
};

export type Verdict =
  | { option: string; total: number; unhappy: string[] }
  | null;

/**
 * Merge wishes into a council decision.
 *
 * @param options   List of valid option strings.
 * @param wishes    Array of wishes from members.
 * @param weights   Optional weight per memberId (default 1, negative treated as 0).
 * @returns Verdict or null if no viable option.
 */
export function councilMerge(
  options: string[],
  wishes: Wish[],
  weights: Record<string, number>,
): Verdict {
  if (options.length === 0) return null;

  // Set of valid options for quick lookup
  const optionSet = new Set(options);

  // Gather members that have at least one wish (any option)
  const members = new Set<string>();
  for (const w of wishes) {
    if (optionSet.has(w.option)) members.add(w.memberId);
  }

  // Prepare structures per option
  type OptInfo = {
    total: number;
    minScore: number; // minimum score among members (missing = 0)
    vetoed: boolean;
    scores: Map<string, number>; // memberId -> clamped score for this option
  };
  const optMap = new Map<string, OptInfo>();
  for (const opt of options) {
    optMap.set(opt, {
      total: 0,
      minScore: 0,
      vetoed: false,
      scores: new Map(),
    });
  }

  // Process wishes
  for (const w of wishes) {
    if (!optionSet.has(w.option)) continue; // ignore unknown options

    const score = Math.max(-1, Math.min(1, w.score)); // clamp
    const weightRaw = weights[w.memberId];
    const weight = weightRaw === undefined ? 1 : Math.max(0, weightRaw);
    const info = optMap.get(w.option)!;

    // Record veto
    if (w.veto) info.vetoed = true;

    // Accumulate total
    info.total += weight * score;

    // Store score for minScore calculation later
    info.scores.set(w.memberId, score);
  }

  // Compute minScore per option (members who sent any wish)
  for (const [opt, info] of optMap.entries()) {
    let min = 0; // start at 0 because missing scores count as 0
    for (const memberId of members) {
      const s = info.scores.get(memberId) ?? 0;
      if (s < min) min = s;
    }
    info.minScore = min;
  }

  // Filter out vetoed options
  const viable: { option: string; info: OptInfo }[] = [];
  for (const [opt, info] of optMap.entries()) {
    if (!info.vetoed) viable.push({ option: opt, info });
  }
  if (viable.length === 0) return null;

  // Determine best total
  const bestTotal = Math.max(...viable.map((v) => v.info.total));

  // Candidates within 0.1 of best total
  const candidates = viable.filter(
    (v) => v.info.total >= bestTotal - 0.1,
  );

  // Choose by highest minScore, then higher total, then alphabetical
  candidates.sort((a, b) => {
    if (b.info.minScore !== a.info.minScore) {
      return b.info.minScore - a.info.minScore;
    }
    if (b.info.total !== a.info.total) {
      return b.info.total - a.info.total;
    }
    return a.option.localeCompare(b.option);
  });

  const chosen = candidates[0];
  const roundedTotal = Math.round(chosen.info.total * 1000) / 1000;

  // Unhappy members: score < 0 for chosen option
  const unhappy: string[] = [];
  for (const memberId of members) {
    const s = chosen.info.scores.get(memberId) ?? 0;
    if (s < 0) unhappy.push(memberId);
  }
  unhappy.sort();

  return {
    option: chosen.option,
    total: roundedTotal,
    unhappy,
  };
}
