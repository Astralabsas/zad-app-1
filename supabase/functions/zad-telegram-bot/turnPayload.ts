// turnPayload.ts — the body Telegram sends to zad-brain's agent_turn.
//
// One brain, one personality (owner 2026-12-02): a voice note answered by voice must be written
// with the same voice_mode instruction the app's voice assistant gets (short spoken sentences,
// the same warmth and dialect), and sampled at the same low temperature. voice_mode is only
// raised when the reply WILL be spoken (an inbound voice note); a text message that happens to
// earn a voice reply later keeps its written reply.

export interface TurnPayloadInput {
  userId: string;
  message: string;
  history: Array<{ role: "user" | "assistant"; text: string }>;
  userText?: string;
  confirmWrites?: boolean;
  /** The reply will be spoken. */
  voiceMode?: boolean;
  /** Resolved client language/dialect hint (e.g. EN, AR-EG). */
  clientLanguage?: string;
}

export function agentTurnPayload(i: TurnPayloadInput): Record<string, unknown> {
  return {
    action: "agent_turn", user_id: i.userId, message: i.message, source: "telegram", history: i.history,
    user_text: i.userText, confirm_writes: i.confirmWrites === true,
    ...(i.voiceMode === true ? { voice_mode: true } : {}),
    ...(i.clientLanguage ? { client_language: i.clientLanguage } : {}),
  };
}
