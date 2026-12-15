export type Hit = { title: string; url: string; price: number | null; snippet: string };
export type Pick = { title: string; host: string; price: number | null; line: string };

const BLOCKED_PATTERNS = ["login", "signin", "sign in", "sign-in", "checkout", "payment", "pay/", "book-now"];

function toArabicIndic(n: number): string {
  const digits = ["٠", "١", "٢", "٣", "٤", "٥", "٦", "٧", "٨", "٩"];
  return String(n)
    .split("")
    .map((ch) => {
      const code = ch.charCodeAt(0);
      if (code >= 48 && code <= 57) {
        return digits[code - 48];
      }
      return ch;
    })
    .join("");
}

function formatTitle(title: string): string {
  const trimmed = title.trim();
  if (trimmed.length > 60) {
    return trimmed.slice(0, 60) + "…";
  }
  return trimmed;
}

export function webPick(hits: Hit[], max = 3): { picks: Pick[]; blocked: number } {
  let blocked = 0;
  const validHits: Hit[] = [];

  for (const hit of hits) {
    const lowerUrl = hit.url.toLowerCase();
    const lowerTitle = hit.title.toLowerCase();

    const isBlocked = BLOCKED_PATTERNS.some((p) => lowerUrl.includes(p) || lowerTitle.includes(p));
    if (isBlocked) {
      blocked++;
      continue;
    }

    let host: string;
    try {
      const parsed = new URL(hit.url);
      if (parsed.protocol !== "http:" && parsed.protocol !== "https:") {
        continue;
      }
      host = parsed.hostname;
      if (host.startsWith("www.")) {
        host = host.slice(4);
      }
    } catch {
      continue;
    }

    validHits.push({ ...hit, url: host });
  }

  const seenHosts = new Set<string>();
  const deduped: Hit[] = [];
  for (const hit of validHits) {
    const host = hit.url;
    if (!seenHosts.has(host)) {
      seenHosts.add(host);
      deduped.push(hit);
    }
  }

  const withPrice = deduped.filter((h) => h.price !== null) as (Hit & { price: number })[];
  const withoutPrice = deduped.filter((h) => h.price === null);

  withPrice.sort((a, b) => a.price - b.price);

  const ordered = [...withPrice, ...withoutPrice];
  const finalHits = ordered.slice(0, max);

  const picks: Pick[] = finalHits.map((hit) => {
    const host = hit.url;
    const title = formatTitle(hit.title);
    let line: string;
    if (hit.price === null) {
      line = `${title} (${host})`;
    } else {
      const roundedPrice = Math.round(hit.price);
      line = `${title} (${host}) - ${toArabicIndic(roundedPrice)}`;
    }
    return { title, host, price: hit.price, line };
  });

  return { picks, blocked };
}
