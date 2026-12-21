/** First EGP amount in an Egyptian Arabic message: «٢ ألف ونص» = 2500, «الف جنيه» = 1000. null if none. */
const END = "(?=\\s|$|[^\\u0600-\\u06FF])"; // Arabic letters are not \w, so \b can't mark a word end.
const MULT = new RegExp(`^\\s*(ألف|الف|آلاف|الاف|مليون)${END}`);
const HALF = new RegExp(`^\\s*ونص${END}`);

export function parseAmountEgp(text: string): number | null {
  const t = text.replace(/[٠-٩]/g, (d) => String("٠١٢٣٤٥٦٧٨٩".indexOf(d))).replace(/٫/g, ".")
    .replace(/(\d)[,٬](?=\d)/g, "$1");
  const m = /\d+(?:\.\d+)?/.exec(t);
  if (!m) {
    if (new RegExp(`(^|\\s)(ألف|الف)${END}`).test(t)) return 1000;
    if (new RegExp(`(^|\\s)(ميت|مية|مائة)${END}`).test(t)) return 100;
    return null;
  }
  let rest = t.slice(m.index + m[0].length);
  const mult = MULT.exec(rest);
  const unit = !mult ? 1 : mult[1] === "مليون" ? 1_000_000 : 1000;
  if (mult) rest = rest.slice(mult[0].length);
  const amount = parseFloat(m[0]) * unit + (HALF.test(rest) ? unit / 2 : 0);
  return Math.round(amount * 100) / 100;
}
