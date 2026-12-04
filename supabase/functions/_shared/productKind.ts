// What a product is: type + variant + brand. The one rule set behind «same product» —
// the app's copy is zad_flutter/lib/shared/inventory/domain/product_identity.dart (same
// tables, same algorithm). productKind_test.ts fails when the two drift, and both run
// zad_flutter/test/fixtures/product_identity_cases.json.
//
//   - an «open» type (water, salt, sugar, eggs): any brand and size is one stock;
//   - any other type: each variant is its own stock, and a name with a word nobody knows
//     stands alone. When unsure, nothing is merged and nothing is asked.
//
// The words are matched against what the scanner and the customer wrote: data, not UI text.

export interface ProductType {
  label: string;
  heads: string[];
  open: boolean;
  neutral: string[];
  not: string[];
  variants: Array<{ label: string; words: string[] }>;
}

export const RULES: {
  packaging: string[];
  units: string[];
  neutral: string[];
  waterBrands: string[];
  brands: string[];
  brandPhrases: string[];
  unclear: string[][];
  types: ProductType[];
} = {
  "packaging": ["عبوه", "كرتونه", "كرتون", "زجاجه", "ازازه", "قزازه", "جالون", "باكو", "باكت", "كيس", "علبه", "شكاره", "شيكاره", "برطمان", "جركن", "كيلو", "لتر", "صندوق", "طبق"],
  "units": ["لتر", "ليتر", "مل", "ملي", "ml", "l", "جالون", "كيلو", "كجم", "كغ", "kg", "جم", "جرام", "غرام", "g", "gm"],
  "neutral": ["معدنيه", "طبيعيه", "طبيعي", "فاخر", "فاخره", "ممتاز", "ممتازه", "طازج", "طازجه", "طازه", "صغير", "صغيره", "كبير", "كبيره", "وسط", "عائلي", "جديد", "نقي", "نقيه", "بسعه", "من", "و", "نص", "ربع", "قطع", "قطعه", "حبه", "حبات", "عبوات", "زجاجات", "اكياس", "علب", "طعام", "للشرب", "شرب", "بيور", "لايف", "معبا", "معباه", "pure", "life", "mineral", "natural", "drinking", "suyu"],
  "waterBrands": ["ايلان", "ايلانو", "داساني", "بوفانا", "اكوافينا", "بركه", "صافي", "نستله", "حياه", "سيوه", "نوفا", "بيرين", "هنا", "مسافي", "اروي", "ريان", "ابراج", "aquafina", "dasani", "nestle", "evian", "masafi", "arwa", "erikli", "sırma", "damla"],
  "brands": ["مراعي", "جهينه", "نادك", "لمار", "دومتي", "بيتي", "ضحي", "وليمه", "شعلان", "بروك", "ليبتون", "عروسه", "عافيه", "كريستال", "ريجينا", "فاين", "زينه"],
  "brandPhrases": ["ابو كاس", "ابو بنت", "عبور لاند"],
  "unclear": [["حليب", "لبن"]],
  "types": [
    {"label": "مياه", "heads": ["ماء", "مياه", "ميه", "مايه", "ميا", "ماي", "مويه", "water", "su", "içme"], "open": true, "neutral": [], "not": ["ورد", "زهر", "غازيه", "غازي", "فوار", "فواره", "صودا", "تونيك", "اكسجين", "مقطر", "مقطره", "نار", "بطاريه", "زمزم", "كولونيا", "هند", "شعير", "رادياتير", "نكهه", "بنكهه", "فلتر", "filter", "sparkling", "tonic", "rose", "coconut"], "variants": []},
    {"label": "رز", "heads": ["رز", "ارز"], "open": false, "neutral": ["حبه", "طويله", "قصيره", "عريضه"], "not": [], "variants": [{"label": "بسمتي", "words": ["بسمتي", "basmati"]}, {"label": "ياسمين", "words": ["ياسمين"]}, {"label": "مصري", "words": ["مصري"]}, {"label": "بني", "words": ["بني", "اسمر"]}, {"label": "سيلا", "words": ["سيلا", "مزه"]}, {"label": "أبيض", "words": ["ابيض"]}]},
    {"label": "سكر", "heads": ["سكر"], "open": true, "neutral": ["ابيض", "ناعم", "خشن"], "not": ["دايت", "ستيفيا", "بديل", "نبات", "خالي"], "variants": [{"label": "بني", "words": ["بني", "اسمر"]}, {"label": "بودرة", "words": ["بودره", "مطحون"]}, {"label": "مكعبات", "words": ["مكعبات"]}]},
    {"label": "ملح", "heads": ["ملح"], "open": true, "neutral": ["ناعم", "خشن", "يود"], "not": ["ليمون", "انجليزي", "استحمام", "غساله", "جلايه", "اطباق"], "variants": []},
    {"label": "دقيق", "heads": ["دقيق", "طحين"], "open": false, "neutral": ["ابيض", "قمح", "متعدد", "استعمالات"], "not": [], "variants": [{"label": "أسمر", "words": ["اسمر", "بر"]}, {"label": "ذرة", "words": ["ذره"]}, {"label": "لوز", "words": ["لوز"]}, {"label": "شوفان", "words": ["شوفان"]}, {"label": "رز", "words": ["رز", "ارز"]}]},
    {"label": "بيض", "heads": ["بيض", "بيضه"], "open": true, "neutral": ["احمر", "ابيض"], "not": ["شوكولاته", "شيكولاته", "كيندر", "سمك"], "variants": [{"label": "سمان", "words": ["سمان"]}, {"label": "بلدي", "words": ["بلدي"]}]},
    {"label": "عيش", "heads": ["عيش", "خبز"], "open": false, "neutral": [], "not": ["غراب"], "variants": [{"label": "بلدي", "words": ["بلدي"]}, {"label": "فينو", "words": ["فينو"]}, {"label": "توست", "words": ["توست"]}, {"label": "شامي", "words": ["شامي", "لبناني", "عربي"]}, {"label": "صاج", "words": ["صاج"]}, {"label": "صامولي", "words": ["صامولي"]}, {"label": "رقاق", "words": ["رقاق"]}, {"label": "أسمر", "words": ["اسمر", "سن", "نخاله"]}]},
    {"label": "مكرونه", "heads": ["مكرونه", "معكرونه"], "open": false, "neutral": [], "not": [], "variants": [{"label": "اسباجتي", "words": ["اسباجتي", "سباجتي", "اسباغيتي", "سباغيتي"]}, {"label": "لازانيا", "words": ["لازانيا"]}, {"label": "شعرية", "words": ["شعريه"]}, {"label": "قلم", "words": ["قلم", "بنا"]}, {"label": "فيتوتشيني", "words": ["فيتوتشيني"]}]},
    {"label": "شاي", "heads": ["شاي"], "open": false, "neutral": ["اسود", "فتله", "ناعم", "خرز", "كيني"], "not": [], "variants": [{"label": "أخضر", "words": ["اخضر"]}, {"label": "بابونج", "words": ["بابونج"]}, {"label": "نعناع", "words": ["نعناع"]}, {"label": "كركديه", "words": ["كركديه"]}, {"label": "ينسون", "words": ["ينسون"]}]},
    {"label": "حليب", "heads": ["حليب"], "open": false, "neutral": ["كامل", "كامله", "دسم", "بقري", "مبستر", "معقم"], "not": ["اطفال"], "variants": [{"label": "خالي اللاكتوز", "words": ["لاكتوز"]}, {"label": "بودرة", "words": ["بودره", "بودر", "مجفف"]}, {"label": "مكثف", "words": ["مكثف"]}, {"label": "مبخر", "words": ["مبخر"]}, {"label": "خالي الدسم", "words": ["خالي", "منزوع"]}, {"label": "قليل الدسم", "words": ["قليل", "لايت"]}, {"label": "لوز", "words": ["لوز"]}, {"label": "صويا", "words": ["صويا"]}, {"label": "شوفان", "words": ["شوفان"]}, {"label": "جوز الهند", "words": ["هند"]}, {"label": "شوكولاتة", "words": ["شوكولاته", "شيكولاته"]}, {"label": "فراولة", "words": ["فراوله"]}, {"label": "رايب", "words": ["رايب"]}]},
    {"label": "لبن", "heads": ["لبن"], "open": false, "neutral": ["كامل", "كامله", "دسم", "بقري", "مبستر", "معقم"], "not": ["اطفال"], "variants": [{"label": "خالي اللاكتوز", "words": ["لاكتوز"]}, {"label": "بودرة", "words": ["بودره", "بودر", "مجفف"]}, {"label": "مكثف", "words": ["مكثف"]}, {"label": "مبخر", "words": ["مبخر"]}, {"label": "خالي الدسم", "words": ["خالي", "منزوع"]}, {"label": "قليل الدسم", "words": ["قليل", "لايت"]}, {"label": "لوز", "words": ["لوز"]}, {"label": "صويا", "words": ["صويا"]}, {"label": "شوفان", "words": ["شوفان"]}, {"label": "جوز الهند", "words": ["هند"]}, {"label": "شوكولاتة", "words": ["شوكولاته", "شيكولاته"]}, {"label": "فراولة", "words": ["فراوله"]}, {"label": "رايب", "words": ["رايب"]}]},
    {"label": "زبادي", "heads": ["زبادي", "روب"], "open": false, "neutral": ["كامل", "دسم"], "not": [], "variants": [{"label": "يوناني", "words": ["يوناني"]}, {"label": "فواكه", "words": ["فواكه", "فراوله"]}, {"label": "لايت", "words": ["لايت", "قليل", "خالي"]}]},
    {"label": "جبنة", "heads": ["جبنه", "جبن"], "open": false, "neutral": ["كامله", "دسم", "شرائح", "مبشوره"], "not": [], "variants": [{"label": "رومي", "words": ["رومي"]}, {"label": "فيتا", "words": ["فيتا"]}, {"label": "شيدر", "words": ["شيدر"]}, {"label": "موتزاريلا", "words": ["موتزاريلا", "موزاريلا", "موتزريلا"]}, {"label": "قريش", "words": ["قريش"]}, {"label": "اسطنبولي", "words": ["اسطنبولي"]}, {"label": "براميلي", "words": ["براميلي"]}, {"label": "مثلثات", "words": ["مثلثات"]}, {"label": "كريمي", "words": ["كريمي"]}, {"label": "فلمنك", "words": ["فلمنك"]}, {"label": "حلوم", "words": ["حلوم", "حلومي"]}, {"label": "بارميزان", "words": ["بارميزان"]}, {"label": "جودة", "words": ["جوده"]}, {"label": "مطبوخة", "words": ["مطبوخه"]}, {"label": "بيضاء", "words": ["بيضاء", "بيضا", "ابيض", "بيضه"]}]},
    {"label": "زيت", "heads": ["زيت"], "open": false, "neutral": ["بكر", "نقي"], "not": ["شعر", "جسم", "بشره", "اطفال", "موتور", "محرك", "سياره", "عربيه", "تشحيم"], "variants": [{"label": "زيتون", "words": ["زيتون"]}, {"label": "عباد الشمس", "words": ["عباد", "دوار"]}, {"label": "ذرة", "words": ["ذره"]}, {"label": "نخيل", "words": ["نخيل", "نخل"]}, {"label": "صويا", "words": ["صويا"]}, {"label": "كانولا", "words": ["كانولا"]}, {"label": "جوز الهند", "words": ["هند"]}, {"label": "سمسم", "words": ["سمسم"]}, {"label": "قلي", "words": ["قلي", "خليط"]}]},
    {"label": "مناديل", "heads": ["مناديل", "محارم"], "open": false, "neutral": ["ورقيه", "ناعمه"], "not": [], "variants": [{"label": "مبللة", "words": ["مبلله", "مبلل"]}, {"label": "مطبخ", "words": ["مطبخ"]}, {"label": "تواليت", "words": ["تواليت", "حمام"]}, {"label": "وجه", "words": ["وجه"]}]}
  ]
};

const WATER = RULES.types[0];
const PACKAGING = new Set(RULES.packaging);
const UNITS = new Set(RULES.units);
const NEUTRAL = new Set(RULES.neutral);
const WATER_BRANDS = new Set(RULES.waterBrands);
const BRANDS = new Set(RULES.brands);
const TYPE_OF_HEAD = new Map<string, ProductType>(RULES.types.flatMap((t) => t.heads.map((h) => [h, t] as const)));
/** Heads that name water only when nothing unknown follows («su böreği» is food). */
const STRICT_HEADS = new Set(["su", "içme"]);
const SIZE = /^[x×]?[0-9٠-٩.,٫/]+(لتر|مل|ملي|جم|جرام|كجم|كيلو|ml|l|g|kg)?[x×]?$/;

/** A name as words: SQL's zad_inventory_name_key, with punctuation dropped. */
export function productWords(name: string | null | undefined): string[] {
  return String(name ?? "")
    .trim()
    .toLowerCase()
    .replace(/[()[\]{}،,؛;:\-+*«»"']/g, " ")
    .replace(/[أإآ]/g, "ا")
    .replace(/ة/g, "ه")
    .replace(/ى/g, "ي")
    .replace(/(\d)([^\d\s.])/g, "$1 $2")
    .replace(/([^\d\s.])(\d)/g, "$1 $2")
    .split(/\s+/)
    .map((w) => (w.startsWith("ال") && w.length > 2 ? w.slice(2) : w))
    .filter((w) => w !== "");
}

const isSize = (w: string) => SIZE.test(w) || UNITS.has(w) || PACKAGING.has(w);
const isFiller = (w: string) => isSize(w) || NEUTRAL.has(w);

/** The words that are not a size or a pack: two names with the same ones differ only in how much. */
export function coreWords(name: string): string[] {
  return productWords(name).filter((w) => !isSize(w));
}

export interface ProductIdentity {
  /** The type's name («جبنة»), or null when the rules do not know the product. */
  type: string | null;
  /** The variant's name («رومي»), or null. */
  variant: string | null;
  /** The stock it belongs to («جبنة رومي»), or null: the name stands alone. */
  label: string | null;
}

const UNKNOWN: ProductIdentity = { type: null, variant: null, label: null };

export function identifyProduct(name: string | null | undefined): ProductIdentity {
  let words = productWords(name);
  while (words.length > 1 && PACKAGING.has(words[0])) words = words.slice(1);
  if (words.length === 0) return UNKNOWN;
  const water: ProductIdentity = { type: WATER.label, variant: null, label: WATER.label };
  const first = words[0];
  let type = TYPE_OF_HEAD.get(first);
  let rest = words.slice(1);
  if (!type) {
    const next = TYPE_OF_HEAD.get(words[1] ?? "");
    if (WATER_BRANDS.has(first)) {
      // «إيلان», «صافي 1.5 لتر», «نستله مياه» — but not «نستله نيدو» or «صافي لبن».
      if (rest.every(isFiller)) return water;
      if (next !== WATER) return UNKNOWN;
    } else if (!(BRANDS.has(first) && next)) {
      return UNKNOWN;
    }
    type = next!;
    rest = words.slice(2);
  }
  const known: ProductIdentity = { type: type.label, variant: null, label: null };
  if (STRICT_HEADS.has(first) && !rest.every((w) => isFiller(w) || WATER_BRANDS.has(w))) return UNKNOWN;
  if (rest.some((w) => type.not.includes(w))) return known;
  const variant = type.variants.find((v) => v.words.some((w) => rest.includes(w)));
  if (variant) return { type: type.label, variant: variant.label, label: `${type.label} ${variant.label}` };
  const plain: ProductIdentity = { type: type.label, variant: null, label: type.label };
  if (type.open) return plain;
  let left = ` ${rest.join(" ")} `;
  for (const phrase of RULES.brandPhrases) left = left.replaceAll(` ${phrase} `, " ");
  const unknown = left.split(" ").filter((w) =>
    w !== "" && !isFiller(w) && !type.neutral.includes(w) && !BRANDS.has(w) && !WATER_BRANDS.has(w)
  );
  return unknown.length === 0 ? plain : known;
}

/** The stock [name] belongs to, or null when it stands alone. */
export function productFamilyOf(name: string): string | null {
  return identifyProduct(name).label;
}

/** A word's type spelled one way («ميه» → «ماء»), or the word itself. */
export function headWord(word: string): string {
  return TYPE_OF_HEAD.get(word)?.heads[0] ?? word;
}

/** Whether the type of [label] is one stock under any brand. */
export function isOpenStock(name: string): boolean {
  const id = identifyProduct(name);
  return id.label !== null && RULES.types.some((t) => t.label === id.type && t.open);
}

/**
 * Whether «دول نفس الحاجة؟» is worth asking: only when it is genuinely unclear. Two names of
 * one stock are already one; two variants or two types are two things. What is left is a
 * dialect pair (حليب/لبن, both plain), and two unknown names that differ only in size or pack.
 */
export function unclearPair(a: string, b: string): "synonym" | "pack" | null {
  const x = identifyProduct(a);
  const y = identifyProduct(b);
  if (x.label && y.label) {
    if (x.variant || y.variant || x.label === y.label) return null;
    return RULES.unclear.some((p) => p.includes(x.label!) && p.includes(y.label!)) ? "synonym" : null;
  }
  if (x.label || y.label) return null;
  const key = (n: string) => [...new Set(coreWords(n))].sort().join(" ");
  const ka = key(a);
  return ka !== "" && ka === key(b) ? "pack" : null;
}
