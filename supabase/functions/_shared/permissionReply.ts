export type Reply = "allow" | "deny" | "later" | "unclear";

const LATER_PHRASES = ["بعدين", "مش دلوقتي", "مش دلوقت", "later"];
const DENY_WORDS = ["لا", "لأ", "لاء", "متردش", "ماتردش", "no", "خاص"];
const DENY_PHRASES = ["خليها ليا"];
const ALLOW_WORDS = ["ايوه", "اه", "ماشي", "تمام", "رد", "اكيد", "yes", "ok", "موافق", "موافقه"];

function normalize(text: string): string {
  let s = text.trim().toLowerCase();
  // Remove Arabic diacritics U+064B–U+0652
  s = s.replace(/[\u064B-\u0652]/g, "");
  // Map alef forms to ا
  s = s.replace(/[أإآ]/g, "ا");
  // Map ى to ي
  s = s.replace(/ى/g, "ي");
  // Map ة to ه
  s = s.replace(/ة/g, "ه");
  // Strip punctuation .,!?؟،
  s = s.replace(/[.,!?؟،]/g, "");
  return s;
}

function containsWholeWord(text: string, word: string): boolean {
  const words = text.split(/\s+/).filter((w) => w.length > 0);
  return words.includes(word);
}

function containsAnyWholeWord(text: string, words: string[]): boolean {
  return words.some((w) => containsWholeWord(text, w));
}

function containsAnySubstring(text: string, phrases: string[]): boolean {
  return phrases.some((p) => text.includes(p));
}

export function parsePermissionReply(text: string): Reply {
  if (text.trim() === "") {
    return "unclear";
  }

  const normalized = normalize(text);

  if (containsAnySubstring(normalized, LATER_PHRASES)) {
    return "later";
  }

  if (containsAnyWholeWord(normalized, DENY_WORDS) || containsAnySubstring(normalized, DENY_PHRASES)) {
    return "deny";
  }

  if (containsAnyWholeWord(normalized, ALLOW_WORDS)) {
    return "allow";
  }

  return "unclear";
}
