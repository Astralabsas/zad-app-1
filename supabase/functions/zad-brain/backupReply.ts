// Plan 3.2: the reply says `backup: true` only when the backup model (Groq) wrote the words the customer reads.
// When the Gemini quota ends, callModel falls out to Groq and returns that model's name; a Gemini reply carries a
// gemini name, and a configured non-Gemini provider carries none.

export function isBackupModel(model: string | undefined): boolean {
  return !!model && !model.startsWith("gemini");
}

/** True when a sentence of [reply] is the backup model's own. A guard or a receipt that replaced the whole reply
 *  leaves none of them, so a system-written reply is not marked. */
export function isBackupReply(reply: string, backupWords: string): boolean {
  if (!backupWords) return false;
  return reply.split(/[\n.!?؟]+/).some((s) => s.trim() !== "" && backupWords.includes(s.trim()));
}
