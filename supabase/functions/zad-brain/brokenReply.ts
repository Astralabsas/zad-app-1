// رد مكسور: سطور كلها نقط وعلامات، أو تفكير الموديل بالإنجليزي متسرّب جوه رد عربي/تركي، أو أماكن فاضية.
// بيتسأل مرتين: عند المزوّد (محاولة كمان) وآخر حاجة قبل ما الرد يطلع للعميل.

/** سطر مفيهوش غير نقط وعلامات ترقيم. الجداول والفواصل (| - =) برّه عن قصد. */
const PUNCT_ONLY = /^(?=.*[.…?؟!])[\s.…?؟!,،;؛:*_]+$/;
const MAX_PUNCT_LINES = 3;
const LEAKED = /let'?s (respond|answer|reply)|looks like something went wrong|let me (think|respond|rephrase)|the user (asks|asked|wants|said|is asking)|we (need|should) to (respond|answer|reply)|(^|\n)[ \t]*(okay|ok|hmm|probably|sorry)[ \t]*(…|\.{3})?[ \t]*(\n|$)|(^|\n)[ \t]*probably(…|\.{3})/i;
const EMPTY_PLACEHOLDER = /\*\*[ \t]*[?؟…]+[ \t]*\*\*/;
const ARABIC_OR_TURKISH = /[\u0621-\u064A]{2}|[ğışİĞŞ]/;

export function isBrokenReply(text: string): boolean {
  if (text.split("\n").filter((l) => PUNCT_ONLY.test(l.trim())).length > MAX_PUNCT_LINES) return true;
  if (EMPTY_PLACEHOLDER.test(text)) return true;
  // العميل اللي بيكتب إنجليزي بياخد رد إنجليزي: «Okay» فيه عادية.
  return ARABIC_OR_TURKISH.test(text) && LEAKED.test(text);
}

export const BROKEN_REPLY_FALLBACK = "معلش، مقدرتش أوصل لإجابة أكيدة دلوقتي. جرّب تسألني بطريقة تانية أو كمان شوية.";

/** لو اللفة كتبت حاجة، العميل لازم يعرف إيه اللي اتعمل (من الإيصالات، مش من كلام الموديل). */
export function brokenReplyFallback(done: readonly string[]): string {
  return done.length > 0 ? `اللي اتعمل: ${done.join("، ")}.` : BROKEN_REPLY_FALLBACK;
}

/** الموديل وقف عند حد الطول في نص كلمة: الرد بينتهي عند آخر جملة كاملة، من غير ترقيم قايمة سايب في الآخر. */
export function wholeSentences(text: string): string {
  const whole = /^[\s\S]*(?:[.!?؟…](?=\s)|\n)/u.exec(text)?.[0].replace(/\n\s*(?:[0-9٠-٩]+[.)-]|[-*•])\s*$/u, "").trimEnd();
  return whole && whole.length > text.length / 3 ? whole : text.trimEnd() + "…";
}
