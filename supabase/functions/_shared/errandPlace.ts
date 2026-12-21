/** Store or place named in an errand text («هات لبن من كارفور وهو راجع» = «كارفور»). null if none or not a store. */
const STOP = new Set(["و", "ب", "بـ", "عشان", "لو", "وهو", "وانت", "وإنت", "من", "عند", "في"]);
const NOT_STORE = new Set(["البيت", "الشغل", "المدرسة"]);

export function errandPlace(text: string): string | null {
  const t = ` ${text.replace(/\s+/g, " ").trim()} `;
  const m = / (من|عند|في) (.*)$/.exec(t);
  if (!m) return null;
  const words: string[] = [];
  for (const raw of m[2].split(" ")) {
    const w = raw.replace(/[،,.؟!].*$/, "");
    if (!w || STOP.has(w) || /^[0-9٠-٩]/.test(w)) break;
    words.push(w);
    if (w !== raw || words.length === 3) break; // punctuation ends the place
  }
  const place = words.join(" ");
  if (place === "السوبر ماركت") return "سوبر ماركت";
  return !place || NOT_STORE.has(place) ? null : place;
}
