/**
 * Per-stage timing for the voice path (item 27: "voice is slow", cause not found in code).
 * Measures only; changes no behaviour. One structured console line per request, read from
 * the Supabase function logs by searching for `[VoiceTiming]` (see docs/agent/VOICE_LATENCY.md).
 *
 * PII rule: the line carries numbers and short tags only (stage names, provider names, sizes,
 * ok flags). Anything else is dropped by `timingLogLine`, so a transcript, a user id or a
 * key can not end up in it by accident.
 */
export type Stages = Record<string, number>;

export function stageTimer(now: () => number = Date.now): {
  /** Close the stage that started at the previous mark (or at the start) and name it. */
  stage: (name: string) => void;
  /** Stages as `<name>_ms` plus `total_ms`. */
  done: () => Stages;
} {
  const t0 = now();
  let last = t0;
  const marks: Stages = {};
  return {
    stage: (name) => {
      const t = now();
      marks[`${name}_ms`] = t - last;
      last = t;
    },
    done: () => ({ ...marks, total_ms: now() - t0 }),
  };
}

const SAFE_TAG = /^[A-Za-z0-9_.:-]{1,40}$/;
const UUID_LIKE = /^[0-9a-f]{8}-[0-9a-f]{4}-/i;

/** `[VoiceTiming] {"fn":...}`: stages are numbers, tags are short safe strings, the rest is dropped. */
export function timingLogLine(
  fn: string,
  action: string,
  stages: Stages,
  tags: Record<string, string | number | boolean | null | undefined> = {},
): string {
  const out: Record<string, string | number | boolean> = {};
  if (SAFE_TAG.test(fn)) out.fn = fn;
  if (SAFE_TAG.test(action)) out.action = action;
  for (const [k, v] of Object.entries(stages)) {
    if (SAFE_TAG.test(k) && typeof v === "number" && Number.isFinite(v)) out[k] = Math.round(v);
  }
  for (const [k, v] of Object.entries(tags)) {
    if (!SAFE_TAG.test(k) || k in out) continue;
    if (typeof v === "number" && Number.isFinite(v)) out[k] = Math.round(v);
    else if (typeof v === "boolean") out[k] = v;
    else if (typeof v === "string" && SAFE_TAG.test(v) && !UUID_LIKE.test(v)) out[k] = v;
  }
  return `[VoiceTiming] ${JSON.stringify(out)}`;
}
