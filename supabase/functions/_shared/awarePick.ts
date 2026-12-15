export type Candidate = {
  key: string;
  kind: "money" | "health" | "family" | "schedule" | "stock" | "travel";
  text: string;
  value: number;
  urgency: number;
  confidence: number;
  reasons: string[];
  alternatives: string[];
}; // value, urgency, confidence in 0..1

export type Context = {
  nowHour: number;
  sleepFrom: number;
  sleepTo: number;
  capLeft: number;
  saidKeys: string[];
  mutedKinds: string[];
};

export type Pick = {
  key: string;
  text: string;
  score: number;
  reasons: string[];
  alternatives: string[];
  confidence: number;
} | null;

export function awarePick(cands: Candidate[], ctx: Context): Pick {
  const inSleep = ctx.sleepFrom > ctx.sleepTo
    ? ctx.nowHour >= ctx.sleepFrom || ctx.nowHour < ctx.sleepTo
    : ctx.nowHour >= ctx.sleepFrom && ctx.nowHour < ctx.sleepTo;

  const restricted = ctx.capLeft <= 0 || inSleep;

  const scored: Array<{ cand: Candidate; score: number }> = [];

  for (const cand of cands) {
    if (restricted && !(cand.kind === "health" && cand.urgency >= 0.9)) {
      continue;
    }
    if (ctx.saidKeys.includes(cand.key)) {
      continue;
    }
    if (ctx.mutedKinds.includes(cand.kind)) {
      continue;
    }
    if (cand.confidence < 0.5) {
      continue;
    }
    if (cand.text.trim() === "") {
      continue;
    }

    const raw = 0.5 * cand.value + 0.3 * cand.urgency + 0.2 * cand.confidence;
    const score = Math.round(raw * 1000) / 1000;
    if (score < 0.55) {
      continue;
    }

    scored.push({ cand, score });
  }

  if (scored.length === 0) {
    return null;
  }

  scored.sort((a, b) => {
    if (b.score !== a.score) {
      return b.score - a.score;
    }
    if (b.cand.urgency !== a.cand.urgency) {
      return b.cand.urgency - a.cand.urgency;
    }
    return a.cand.key < b.cand.key ? -1 : a.cand.key > b.cand.key ? 1 : 0;
  });

  const best = scored[0];
  return {
    key: best.cand.key,
    text: best.cand.text,
    score: best.score,
    reasons: best.cand.reasons.map((r) => r.trim()).filter(Boolean).slice(0, 2),
    alternatives: best.cand.alternatives.map((a) => a.trim()).filter(Boolean).slice(0, 3),
    confidence: best.cand.confidence,
  };
}
