// «مين كسب كاس العالم للأندية آخر مرة؟»: الموديل كان بيحط سنة من ذاكرته («… 2023 winner») فالبحث يرجّع النسخة
// القديمة والرد يطلع غلط (فحص القبول وقع بيها في نشرتين يوم ١٩/١٢/٢٠٢٦). السنة تفضل بس لو العميل هو اللي قالها.
const LATEST = /[اآأ]خر|[اأ]حدث|دلوقتي|الحالي|النهارد[هة]|اليوم|latest|current|last|newest/i;
const YEAR = /(?<!\d)(?:(?:19|20)\d{2}|(?:١٩|٢٠)[٠-٩]{2})(?:\s*[-/–]\s*(?:\d{2,4}|[٠-٩]{2,4}))?(?!\d)/g;

export function dropGuessedYear(query: string, said: string | undefined): string {
  if (!said || !LATEST.test(said) || said.search(YEAR) >= 0) return query;
  return query.replace(YEAR, " ").replace(/\s+/g, " ").trim() || query;
}
