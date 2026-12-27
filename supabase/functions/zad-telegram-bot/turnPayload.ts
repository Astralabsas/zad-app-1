// turnPayload.ts — the body Telegram sends to zad-brain's agent_turn.
//
// One brain, one personality (owner 2026-12-02): a voice note answered by voice must be written
// with the same voice_mode instruction the app's voice assistant gets (short spoken sentences,
// the same warmth and dialect), and sampled at the same low temperature. voice_mode is only
// raised when the reply WILL be spoken (an inbound voice note); a text message that happens to
// earn a voice reply later keeps its written reply.

import { normalizeLockedLanguage } from "../_shared/dialect.ts";

export type TurnLanguage = "ar" | "en" | "tr";

export interface TurnPayloadInput {
  userId: string;
  message: string;
  history: Array<{ role: "user" | "assistant"; text: string }>;
  userText?: string;
  confirmWrites?: boolean;
  /** The reply will be spoken. */
  voiceMode?: boolean;
  /** Explicit turn language lock ("ar" | "en" | "tr"). */
  language?: TurnLanguage;
  /** Deterministic request key so zad_charge_once prevents double-charging on webhook retries. */
  requestId?: string;
}

export function agentTurnPayload(i: TurnPayloadInput): Record<string, unknown> {
  const requestId = typeof i.requestId === "string" ? i.requestId.trim() : "";
  return {
    action: "agent_turn", user_id: i.userId, message: i.message, source: "telegram", history: i.history,
    user_text: i.userText, confirm_writes: i.confirmWrites === true,
    ...(i.voiceMode === true ? { voice_mode: true } : {}),
    ...(i.language ? { language: i.language } : {}),
    ...(requestId ? { request_id: requestId } : {}),
  };
}

const CURRENCY_CODES = /\b(?:EGP|SAR|AED|KWD|QAR|BHD|OMR|JOD|LBP|IQD|SYP|YER|LYD|SDG|MAD|TND|DZD|TRY|USD|EUR|GBP)\b/g;

const TURKISH_WORDS = new Set([
  "merhaba", "selam", "evet", "hayir", "tesekkur", "tesekkurler", "lutfen",
  "bakiye", "butce", "harcama", "harcadim", "odedim", "ekle", "sil",
  "bugun", "yarin", "dun", "kadar", "kac", "lira", "ilac", "kahve",
  "aldim", "nasil", "ne", "tamam", "liste", "market",
]);

const ENGLISH_WORDS = new Set([
  "hi", "hello", "hey", "yes", "no", "ok", "okay", "thanks", "thank", "please",
  "help", "spent", "spend", "paid", "pay", "bought", "buy", "got", "add",
  "added", "remove", "delete", "edit", "update", "change", "check", "show",
  "list", "balance", "budget", "total", "today", "yesterday", "tomorrow",
  "week", "month", "left", "remaining", "how", "what", "when", "where",
  "who", "why", "lunch", "dinner", "breakfast", "coffee", "milk", "bread",
  "water", "taxi", "rent", "bills", "groceries", "medicine", "pharmacy",
  "pantry", "family", "summary", "report", "status", "undo", "cancel",
]);

/**
 * Detects an explicit language ("ar" | "en" | "tr") from user-authored text,
 * including short English phrases like "Paid 120 TRY for lunch" or "Spent 50 TRY".
 * Returns null for numbers/currency-only or ambiguous tokens so the caller can
 * fall back to account `ui_language` / resolved `chatDialect`.
 */
export function detectTextLanguage(text: string): TurnLanguage | null {
  const t = String(text ?? "").trim();
  if (!t) return null;

  const withoutCurrency = t.replace(CURRENCY_CODES, " ");
  const arabic = (t.match(/[\u0600-\u06FF]/g) ?? []).length;
  const latin = (withoutCurrency.match(/[A-Za-z]/g) ?? []).length;

  if (arabic > 0 && !(latin > 12 && latin > arabic * 3)) {
    return "ar";
  }
  if (latin === 0) return null;

  if (/[çğıöşüÇĞİÖŞÜ]/.test(withoutCurrency)) return "tr";
  const words = withoutCurrency.match(/[A-Za-z]+/g) ?? [];
  const lower = words.map((w) => w.toLowerCase());
  if (lower.some((w) => TURKISH_WORDS.has(w))) return "tr";

  if (words.length >= 2 || latin >= 12 || lower.some((w) => ENGLISH_WORDS.has(w))) {
    return "en";
  }
  return null;
}

/**
 * Resolves the turn language with priority:
 * 1. Explicit language detected in inbound user text
 * 2. Account `ui_language` ("ar" | "en" | "tr")
 * 3. Account preferred dialect ("TR" -> "tr", "EN" -> "en")
 * 4. Resolved chat dialect ("EN" -> "en", else "ar")
 */
export function resolveTurnLanguageFromState(input: {
  text?: string | null;
  uiLanguage?: unknown;
  preferredDialect?: unknown;
  botDialect?: string | null;
}): TurnLanguage {
  if (input.text) {
    const fromText = detectTextLanguage(input.text);
    if (fromText) return fromText;
  }
  const ui = normalizeLockedLanguage(input.uiLanguage);
  if (ui) return ui;

  const pref = typeof input.preferredDialect === "string" ? input.preferredDialect.trim().toUpperCase() : "";
  if (pref === "TR") return "tr";
  if (pref === "EN") return "en";

  return input.botDialect === "EN" ? "en" : input.botDialect === "TR" ? "tr" : "ar";
}
