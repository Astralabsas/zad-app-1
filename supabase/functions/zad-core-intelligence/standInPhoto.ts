// صورة احتياطية من Pexels لترشيح SHEIN لما Unsplash مايرجّعش حاجة (ومفتاحه مش متظبط في الإنتاج).
// Pexels مابتبحثش بالعربي، فالكلمة بتتحوّل بقاموس صغير بنفس أصناف SHEIN_TOPIC؛ صنف مش معروف = من غير صورة،
// أحسن من صورة غلط.

const TERMS: ReadonlyArray<[RegExp, string]> = [
  [/مفارش|ملايه|ملايات|سرير/, "bedding set"],
  [/ستاير|ستاره|ستارة/, "curtains"],
  [/سجاد/, "rug"],
  [/مخدات|مخده|مخدة|وسائد/, "cushions"],
  [/فستان|فساتين/, "dress"],
  [/عبايه|عباية|عبايات/, "abaya"],
  [/بلوز/, "blouse"],
  [/قميص|قمصان/, "shirt"],
  [/بنطلون/, "trousers"],
  [/جيبه|جيبة|تنوره|تنورة/, "skirt"],
  [/جزمه|جزمة|حذاء|احذيه|أحذية/, "shoes"],
  [/شنط/, "handbag"],
  [/[اإأ]كسسوار/, "fashion accessories"],
  [/بيبي|مواليد/, "baby clothes"],
  [/[اأ]طفال|عيال/, "kids clothing"],
  [/ميكب|مكياج/, "makeup products"],
  [/عطر|عطور/, "perfume bottle"],
  [/كريم|بشر[هة]/, "skincare products"],
  [/شعر/, "hair accessories"],
  [/منظم|تنظيم|تخزين|علب/, "storage organizer"],
  [/مطبخ/, "kitchen accessories"],
  [/ديكور/, "home decor"],
  [/لبس|ملابس|هدوم/, "clothing"],
];

export function standInTerm(query: string): string | null {
  const q = query.replace(/\s+/g, " ").trim().toLowerCase().slice(0, 80);
  if (!q) return null;
  const hit = TERMS.find(([re]) => re.test(q));
  if (hit) return hit[1];
  return /\p{Script=Arabic}/u.test(q) ? null : q;
}

export async function pexelsStandIn(query: string, apiKey: string, fetchFn: typeof fetch = fetch): Promise<string | null> {
  const term = standInTerm(query);
  if (!term || !apiKey) return null;
  try {
    const resp = await fetchFn("https://api.pexels.com/v1/search?per_page=3&orientation=square&query=" + encodeURIComponent(term), {
      headers: { Authorization: apiKey },
      signal: AbortSignal.timeout(6000),
    });
    if (!resp.ok) {
      console.warn(`[CoreIntel] pexels ${resp.status} for stand-in "${term}"`);
      return null;
    }
    const data = await resp.json() as { photos?: Array<{ src?: { medium?: unknown } }> };
    const url = data?.photos?.map((p) => p?.src?.medium).find((u) => typeof u === "string" && u.startsWith("https://"));
    return typeof url === "string" ? url : null;
  } catch (e) {
    console.warn("[CoreIntel] pexels stand-in failed:", (e as Error).message);
    return null;
  }
}
