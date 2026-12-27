export type Candidate = {
  key: string;
  kind:
    | "money"
    | "health"
    | "family"
    | "schedule"
    | "stock"
    | "travel";
  text: string;
  value: number; // 0..1
  urgency: number; // 0..1
  confidence: number; // 0..1
  reasons: string[];
  alternatives: string[];
};

export type Context = {
  nowHour: number; // 0..23
  sleepFrom: number;
  sleepTo: number;
  capLeft: number;
  saidKeys: string[];
  mutedKinds: string[];
};

export type Pick =
  | {
      key: string;
      text: string;
      score: number;
      reasons: string[];
      alternatives: string[];
      confidence: number;
    }
  | null;

function isSleepHour(now: number, from: number, to: number): boolean {
  if (from === to) return false; // no sleep
  if (from < to) {
    return now >= from && now < to;
  }
  // wrap around midnight
  return now >= from || now < to;
}

export function awarePick(
  cands: Candidate[],
  ctx: Context,
): Pick {
  const { nowHour, sleepFrom, sleepTo, capLeft, saidKeys, mutedKinds } = ctx;

  // Determine if we are in sleep period
  const inSleep = isSleepHour(nowHour, sleepFrom, sleepTo);

  // Filter candidates (health+urgent>=0.9 bypasses confidence/threshold/cap/sleep per spec)
  const filtered = cands.filter((c) => {
    if (saidKeys.includes(c.key)) return false;
    if (mutedKinds.includes(c.kind)) return false;
    if (c.text.trim() === "") return false;
    const urgentHealth = c.kind === "health" && c.urgency >= 0.9;
    if (!urgentHealth && c.confidence < 0.5) return false;
    return true;
  });

  if (filtered.length === 0) return null;

  // Compute scores and apply thresholds
  const scored = filtered.map((c) => {
    const score = Math.round((0.5 * c.value + 0.3 * c.urgency + 0.2 * c.confidence) * 1000) / 1000;
    return { cand: c, score };
  }).filter(({ cand, score }) => {
    if (cand.kind === "health" && cand.urgency >= 0.9) return true;
    return score >= 0.55;
  });

  if (scored.length === 0) return null;

  // Determine if we are allowed to speak (cap and sleep) unless health urgent exception
  const allowed = (capLeft > 0 && !inSleep);
  // Find best candidate
  let best = scored[0];
  for (let i = 1; i < scored.length; i++) {
    const cur = scored[i];
    if (cur.score > best.score) {
      best = cur;
    } else if (cur.score === best.score) {
      if (cur.cand.urgency > best.cand.urgency) {
        best = cur;
      } else if (cur.cand.urgency === best.cand.urgency) {
        if (cur.cand.key < best.cand.key) best = cur;
      }
    }
  }

  // If not allowed and not health urgent exception, quiet
  if (!allowed) {
    if (!(best.cand.kind === "health" && best.cand.urgency >= 0.9)) {
      return null;
    }
  }

  // Prepare reasons and alternatives (trim, non-empty, caps)
  const reasons = best.cand.reasons
    .map((r) => r.trim())
    .filter((r) => r !== "")
    .slice(0, 2);
  const alternatives = best.cand.alternatives
    .map((a) => a.trim())
    .filter((a) => a !== "")
    .slice(0, 3);

  return {
    key: best.cand.key,
    text: best.cand.text,
    score: best.score,
    reasons,
    alternatives,
    confidence: best.cand.confidence,
  };
}
