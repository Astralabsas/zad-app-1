// بحث في متاجر محلية لكل بلد. دالة نقية: من غير شبكة، ومن غير باراميترات أفلييت.
// تركيا (TR)، الإمارات (AE)، والمغرب والجزائر وتونس (MA/DZ/TN). أي بلد تاني أو كلمة فاضية ⇒ [].
// مصر والسعودية بيمشوا على لينك أمازون بتاج المالك (commissionLinks). متاجر معروفة بدومينها بس، لينك بحث من غير أي
// باراميتر عمولة، من غير سحب ولا خدمة جديدة. بلد مالوش متجر متأكد منه مالوش سطر هنا (مش بنخمّن دومين).

export interface LocalStoreLink {
  store: string;
  url: string;
}

type Store = { store: string; build: (q: string) => string };

const TR_STORES: Store[] = [
  { store: "Amazon Türkiye", build: (q) => `https://www.amazon.com.tr/s?k=${q}` },
  { store: "Trendyol", build: (q) => `https://www.trendyol.com/sr?q=${q}` },
];

const jumia = (host: string): Store => ({ store: "Jumia", build: (q) => `https://${host}/catalog/?q=${q}` });

const STORES: Record<string, Store[]> = {
  TR: TR_STORES,
  AE: [
    { store: "Amazon.ae", build: (q) => `https://www.amazon.ae/s?k=${q}` },
    { store: "Noon", build: (q) => `https://www.noon.com/uae-en/search/?q=${q}` },
  ],
  MA: [jumia("www.jumia.ma")],
  DZ: [jumia("www.jumia.dz")],
  TN: [jumia("www.jumia.com.tn")],
};

/** روابط بحث في متاجر البلد [country]، أو [] لو البلد مش مدعوم أو الكلمة فاضية. مابترميش. */
export function localStoreSearch(country: string | null | undefined, term: string): LocalStoreLink[] {
  try {
    if (typeof country !== "string") return [];
    const stores = STORES[country.toUpperCase()];
    if (!stores) return [];
    if (typeof term !== "string") return [];
    const q = term.trim();
    if (!q) return [];
    const encoded = encodeURIComponent(q);
    return stores.map(({ store, build }) => ({ store, url: build(encoded) }));
  } catch {
    return [];
  }
}
