// خطة ٤.٢: اللي اتمنع بسبب السقف اليومي يتجمع في سطر واحد بدل ما يضيع.
export type HeldItem = { title: string; topic?: string };

const AR_DIGITS = "٠١٢٣٤٥٦٧٨٩";
const arNum = (n: number) => String(n).replace(/\d/g, (d) => AR_DIGITS[Number(d)]);
const trim = (s: string, max = 30) => (s.length > max ? s.slice(0, max - 1) + "…" : s);

/** «فاتك النهارده: عروض، اشتراك نتفليكس بكرة و٢ كمان»، أو null لو مفيش حاجة. */
export function digestLine(items: HeldItem[], max = 3): string | null {
  const groups: string[] = [];
  const seenTitles = new Set<string>();
  for (const it of items) {
    const title = it.title.trim();
    if (!title || seenTitles.has(title)) continue;
    seenTitles.add(title);
    const label = (it.topic ?? "").trim() || title;
    if (!groups.includes(label)) groups.push(label);
  }
  if (groups.length === 0) return null;
  const shown = groups.slice(0, max).map((g) => trim(g)).join("، ");
  const rest = groups.length - max;
  return `فاتك النهارده: ${shown}${rest > 0 ? ` و${arNum(rest)} كمان` : ""}`;
}
