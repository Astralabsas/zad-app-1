// بحث في متاجر محلية لكل بلد. دالة نقية: من غير شبكة، ومن غير باراميترات أفلييت.
// حالياً: تركيا (TR) بس. أي بلد تاني أو كلمة فاضية ⇒ [].

export interface LocalStoreLink {
  store: string;
  url: string;
}

const TR_STORES: { store: string; build: (q: string) => string }[] = [
  { store: "Amazon Türkiye", build: (q) => `https://www.amazon.com.tr/s?k=${q}` },
  { store: "Trendyol", build: (q) => `https://www.trendyol.com/sr?q=${q}` },
];

/** روابط بحث في متاجر البلد [country]، أو [] لو البلد مش مدعوم أو الكلمة فاضية. مابترميش. */
export function localStoreSearch(country: string | null | undefined, term: string): LocalStoreLink[] {
  try {
    if (typeof country !== "string" || country.toUpperCase() !== "TR") return [];
    if (typeof term !== "string") return [];
    const q = term.trim();
    if (!q) return [];
    const encoded = encodeURIComponent(q);
    return TR_STORES.map(({ store, build }) => ({ store, url: build(encoded) }));
  } catch {
    return [];
  }
}
