export interface OpenEvent {
  id: string;
  kind: string;
  title: string;
  place: string | null;
  event_at: string | null;
  created_at: string;
}

export interface NewEvent {
  kind: string;
  title: string;
  place: string | null;
  event_at: string | null;
}

export function normalizeTitle(s: string): string {
  // Remove Arabic diacritics (U+064B..U+0652) and tatweel (U+0640)
  let res = s.replace(/[\u064B-\u0652\u0640]/g, "");
  // Map أ إ آ to ا
  res = res.replace(/[أإآ]/g, "ا");
  // Map ى to ي
  res = res.replace(/ى/g, "ي");
  // Map ة to ه
  res = res.replace(/ة/g, "ه");
  // Map Arabic-Indic digits ٠-٩ to 0-9
  res = res.replace(/[٠-٩]/g, (d) => (d.charCodeAt(0) - 0x0660).toString());
  // Lowercase
  res = res.toLowerCase();
  // Replace any run of non-letter non-digit chars with one space
  res = res.replace(/[^\p{L}\p{N}]+/gu, " ");
  // Trim
  return res.trim();
}

export function findSameEvent(
  next: NewEvent,
  open: OpenEvent[],
  nowMs: number,
): string | null {
  const SEVEN_DAYS = 7 * 24 * 3600 * 1000;
  const THREE_DAYS = 3 * 24 * 3600 * 1000;

  const normNext = normalizeTitle(next.title);
  if (!normNext) return null;

  const matches = open.filter((o) => {
    // 1. same kind
    if (next.kind !== o.kind) return false;

    // 2. nowMs - Date.parse(created_at) <= 7 days
    const createdMs = Date.parse(o.created_at);
    if (nowMs - createdMs > SEVEN_DAYS) return false;

    // 3. titles match
    const normOpen = normalizeTitle(o.title);
    if (!normOpen) return false;

    let titleMatch = false;
    if (normNext === normOpen) {
      titleMatch = true;
    } else if (
      Math.min(normNext.length, normOpen.length) >= 4 &&
      (normNext.includes(normOpen) || normOpen.includes(normNext))
    ) {
      titleMatch = true;
    } else {
      const tokensA = normNext.split(" ").filter(Boolean);
      const tokensB = normOpen.split(" ").filter(Boolean);
      const setA = new Set(tokensA);
      const setB = new Set(tokensB);
      const intersection = [...setA].filter((t) => setB.has(t));
      const union = new Set([...setA, ...setB]);
      if (union.size > 0 && (intersection.length / union.size) >= 0.6) {
        titleMatch = true;
      }
    }
    if (!titleMatch) return false;

    // 4. unless kind === "shipment": if both event_at are non-null and |difference| > 3 days, not a match
    if (next.kind !== "shipment") {
      if (next.event_at && o.event_at) {
        const diff = Math.abs(Date.parse(next.event_at) - Date.parse(o.event_at));
        if (diff > THREE_DAYS) return false;
      }
    }

    return true;
  });

  if (matches.length === 0) return null;

  // If several match, return the one with the latest created_at
  matches.sort((a, b) => Date.parse(b.created_at) - Date.parse(a.created_at));
  return matches[0].id;
}
