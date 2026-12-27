export type Hit = {
  title: string;
  url: string;
  price: number | null;
  snippet: string;
};

export type Pick = {
  title: string;
  host: string;
  price: number | null;
  line: string;
};

function getHost(urlStr: string): string | null {
  try {
    const url = new URL(urlStr);
    if (url.protocol !== "http:" && url.protocol !== "https:") return null;
    let host = url.hostname.toLowerCase();
    if (host.startsWith("www.")) host = host.slice(4);
    return host;
  } catch {
    return null;
  }
}

function isBlocked(hit: Hit): boolean {
  const blockedWords = [
    "login",
    "signin",
    "checkout",
    "payment",
    "pay/",
    "book-now",
  ];
  const lowerTitle = hit.title.toLowerCase();
  const lowerPath = (() => {
    try {
      return new URL(hit.url).pathname.toLowerCase();
    } catch {
      return "";
    }
  })();
  return blockedWords.some((w) => lowerTitle.includes(w) || lowerPath.includes(w));
}

function toArabicIndic(num: number): string {
  const digits = ["٠", "١", "٢", "٣", "٤", "٥", "٦", "٧", "٨", "٩"];
  return String(num)
    .split("")
    .map((c) => (c >= "0" && c <= "9" ? digits[parseInt(c, 10)] : c))
    .join("");
}

function formatLine(hit: Hit, host: string): string {
  const trimmedTitle = hit.title.trim();
  const title =
    trimmedTitle.length > 60
      ? trimmedTitle.slice(0, 60) + "…"
      : trimmedTitle;
  if (hit.price === null) {
    return `${title} (${host})`;
  } else {
    const rounded = Math.round(hit.price);
    return `${title} (${host}) - ${toArabicIndic(rounded)}`;
  }
}

export function webPick(
  hits: Hit[],
  max = 3,
): { picks: Pick[]; blocked: number } {
  let blocked = 0;
  const seen = new Set<string>();
  const processed: Pick[] = [];

  for (const hit of hits) {
    if (isBlocked(hit)) {
      blocked++;
      continue;
    }

    const host = getHost(hit.url);
    if (!host) continue; // invalid URL, not counted as blocked

    if (seen.has(host)) continue;
    seen.add(host);

    processed.push({
      title: hit.title,
      host,
      price: hit.price,
      line: formatLine(hit, host),
    });
  }

  // Separate priced and unpriced
  const priced = processed.filter((p) => p.price !== null) as (Pick & {
    price: number;
  })[];
  const unpriced = processed.filter((p) => p.price === null);

  priced.sort((a, b) => a.price - b.price);

  const ordered = [...priced, ...unpriced].slice(0, max);

  return { picks: ordered, blocked };
}
