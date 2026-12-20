// «مين كسب كاس العالم للأندية آخر مرة؟»: الموديل كان بيحط سنة من ذاكرته («… 2023 winner») فالبحث يرجّع النسخة
// القديمة والرد يطلع غلط (فحص القبول وقع بيها في نشرتين يوم ١٩/١٢/٢٠٢٦). السنة تفضل بس لو العميل هو اللي قالها.
const LATEST = /[اآأ]خر|[اأ]حدث|دلوقتي|الحالي|النهارد[هة]|اليوم|latest|current|last|newest/i;
const YEAR = /(?<!\d)(?:(?:19|20)\d{2}|(?:١٩|٢٠)[٠-٩]{2})(?:\s*[-/–]\s*(?:\d{2,4}|[٠-٩]{2,4}))?(?!\d)/g;

export function dropGuessedYear(query: string, said: string | undefined): string {
  if (!said || !LATEST.test(said) || said.search(YEAR) >= 0) return query;
  return query.replace(YEAR, " ").replace(/\s+/g, " ").trim() || query;
}

// «The current world champions are Chelsea» كانت جوه أول نتيجة والموديل رد من ذاكرته ونسبها لويكيبيديا. لما الجملة
// اتحطت قبل النتايج ردوا صح ١٢ من ١٢ (gemini-3.1-flash-lite لوحده: من ٠ من ٣ لـ٦ من ٦، ٢٠/١٢/٢٠٢٦).
const HOLDER = "champions?|holders?|winners?|president|prime minister|minister|king|coach|manager|captain|ceo";
const CURRENT_EN = new RegExp(`\\b(?:current|reigning|defending|incumbent)\\b(?:\\s+[\\w-]+){0,4}\\s+(?:${HOLDER})\\b`, "i");
const CURRENT_AR = /(?:البطل|بطل\S*|حامل\S*|الرئيس|رئيس\S*|المدرب|مدرب\S*|الوزير|وزير\S*|الملك|القائد)(?:\s+\S+){0,5}\s+الحالي|حامل(?:ة)? اللقب/;

/** السطر اللي بيتحط قبل النتايج لسؤال عن «آخر/الحالي»، أو "" لو مفيش جملة بتقول مين الحالي. */
export function currentHolderLine(hits: ReadonlyArray<{ title: string; snippet: string }>, said: string | undefined): string {
  if (!said || !LATEST.test(said)) return "";
  for (const h of hits) {
    const sentence = h.snippet.split(/(?<=[.!؟?])\s+|\n+/).find((x) => CURRENT_EN.test(x) || CURRENT_AR.test(x));
    if (sentence) {
      return `**الجملة اللي بتقول الحالي في النتايج:** «${sentence.trim().slice(0, 240)}» (${h.title}). ` +
        "جاوب منها. لو ذاكرتك بتقول اسم تاني فذاكرتك أقدم، وماتقولش سنة مش مكتوبة في النتايج.\n\n";
    }
  }
  return "";
}
