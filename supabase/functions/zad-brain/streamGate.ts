/**
 * E23: the streaming protocol's moving parts, as pure pieces (no network, no model).
 *
 * Frames the app reads on `agent_turn_stream` (`data: {json}`):
 *   {t}              a piece of reply text to append.
 *   {status}         a gentle "still working" hint ("checking"): the first model call of a
 *                    tool-hinted turn is held server-side until it is known to be final text.
 *   {reset:true}     "stream_reset": the text streamed so far is void (a widened or narrowed
 *                    retry is replacing it); the client clears the bubble's streamed text.
 *   {done:true,...}  the turn, with the final `reply` that always wins.
 */

export interface StreamSink {
  /** A piece of reply text. */
  text: (delta: string) => void;
  /** A status hint, e.g. "checking". */
  status?: (status: string) => void;
  /** stream_reset: forget everything streamed so far. */
  reset?: () => void;
}

/** Holds the first model call's text while we do not yet know it is the final reply. */
export function createHold() {
  let held = "";
  return {
    onText: (d: string) => { held += d; },
    /** What was held, for a reply that turned out to be final. */
    take: () => { const t = held; held = ""; return t; },
    discard: () => { held = ""; },
    get size() { return held.length; },
  };
}

/** Wraps the sink to remember whether text reached the client, so a retry can reset it. */
export function trackSink(sink: StreamSink) {
  let emitted = 0;
  return {
    text: (d: string) => { emitted += d.length; sink.text(d); },
    status: (s: string) => sink.status?.(s),
    /** Sends stream_reset only if something was actually streamed; returns whether it did. */
    resetIfEmitted: (): boolean => {
      if (emitted === 0) return false;
      emitted = 0;
      sink.reset?.();
      return true;
    },
    get emitted() { return emitted; },
  };
}

/**
 * How the first model call of a turn behaves.
 *  - "stream": no tool hint, text goes out as written (it may still be reset by a widen retry).
 *  - "hold": a tool hint narrowed the tools, so a text-only first reply is always retried with
 *    the narrowed tools; keep its text server-side and say "checking" instead.
 *  - "plain": no streaming (later loops, or no sink).
 */
export function firstCallMode(turn: number, hasSink: boolean, narrowedCount: number): "stream" | "hold" | "plain" {
  if (turn !== 0 || !hasSink) return "plain";
  return narrowedCount === 0 ? "stream" : "hold";
}
