/// What a product is: type + variant + brand. The one rule set behind «same
/// product» — the server's copy is
/// `supabase/functions/_shared/productKind.ts` (same tables, same algorithm).
/// `productKind_test.ts` fails when the tables drift, and both run
/// `test/fixtures/product_identity_cases.json`.
///
/// * an «open» type (water, salt, sugar, eggs): any brand and size is one
///   stock;
/// * any other type: each variant is its own stock, and a name with a word
///   nobody knows stands alone. When unsure, nothing is merged.
///
/// The words are matched against what the scanner and the customer wrote: data,
/// not UI text.
library;

import 'dart:convert';

// l10n: data-begin
/// The tables, as JSON so the server's test can compare them word for word.
const String kProductRulesJson = '''
{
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
}
''';
// l10n: data-end

/// A product type and its variants.
class ProductType {
  /// Reads one entry of [kProductRulesJson].
  new(Map<String, dynamic> json)
    : label = json['label'] as String,
      heads = _words(json['heads']),
      open = json['open'] as bool,
      neutral = _words(json['neutral']),
      not = _words(json['not']),
      variants = <({String label, List<String> words})>[
        for (final v in (json['variants'] as List<dynamic>)
            .cast<Map<String, dynamic>>())
          (label: v['label'] as String, words: _words(v['words'])),
      ];

  /// «جبنة».
  final String label;

  /// First words that name it; the first is the usual spelling.
  final List<String> heads;

  /// One stock under any brand.
  final bool open;

  /// Words that never distinguish within this type.
  final List<String> neutral;

  /// Words that make it another thing altogether («ماء ورد»).
  final List<String> not;

  /// Its variants, most telling first.
  final List<({String label, List<String> words})> variants;
}

List<String> _words(Object? list) => (list! as List<dynamic>).cast<String>();

final Map<String, dynamic> _rules =
    jsonDecode(kProductRulesJson) as Map<String, dynamic>;
final List<ProductType> _types = <ProductType>[
  for (final t in (_rules['types'] as List<dynamic>)
      .cast<Map<String, dynamic>>())
    ProductType(t),
];
final Set<String> _packaging = _words(_rules['packaging']).toSet();
final Set<String> _units = _words(_rules['units']).toSet();
final Set<String> _neutral = _words(_rules['neutral']).toSet();
final Set<String> _waterBrands = _words(_rules['waterBrands']).toSet();
final Set<String> _brands = _words(_rules['brands']).toSet();
final Map<String, ProductType> _typeOfHead = <String, ProductType>{
  for (final t in _types)
    for (final h in t.heads) h: t,
};

/// Heads that name water only when nothing unknown follows («su böreği» is
/// food).
const Set<String> _strictHeads = <String>{'su', 'içme'}; // l10n: data

final RegExp _size = RegExp(
  r'^[x×]?[0-9٠-٩.,٫/]+(لتر|مل|ملي|جم|جرام|كجم|كيلو|ml|l|g|kg)?[x×]?$', // l10n: data
);

/// A name as words: SQL's `zad_inventory_name_key`, with punctuation dropped.
List<String> productWords(String name) => name
    .trim()
    .toLowerCase()
    .replaceAll(RegExp(r'''[()\[\]{}،,؛;:\-+*«»"']'''), ' ') // l10n: data
    .replaceAll(RegExp('[أإآ]'), 'ا') // l10n: data
    .replaceAll('ة', 'ه') // l10n: data
    .replaceAll('ى', 'ي') // l10n: data
    .replaceAllMapped(RegExp(r'(\d)([^\d\s.])'), (m) => '${m[1]} ${m[2]}')
    .replaceAllMapped(RegExp(r'([^\d\s.])(\d)'), (m) => '${m[1]} ${m[2]}')
    .split(RegExp(r'\s+'))
    .map(
      (w) =>
          w.startsWith('ال') && w.length > 2 ? w.substring(2) : w, // l10n: data
    )
    .where((w) => w.isNotEmpty)
    .toList();

/// A pack word written before the product: «عبوة», «كيس».
bool isPackagingWord(String word) => _packaging.contains(word);

bool _isSize(String w) =>
    _size.hasMatch(w) || _units.contains(w) || _packaging.contains(w);

bool _isFiller(String w) => _isSize(w) || _neutral.contains(w);

/// What the rules know about a name. `type` null: nothing. `label` null: the
/// name stands alone.
typedef ProductIdentity = ({String? type, String? variant, String? label});

const ProductIdentity _unknown = (type: null, variant: null, label: null);

/// Reads [name].
ProductIdentity identifyProduct(String name) {
  var words = productWords(name);
  while (words.length > 1 && _packaging.contains(words.first)) {
    words = words.sublist(1);
  }
  if (words.isEmpty) return _unknown;
  final water = _types.first;
  final first = words.first;
  var type = _typeOfHead[first];
  var rest = words.sublist(1);
  if (type == null) {
    final next = words.length > 1 ? _typeOfHead[words[1]] : null;
    if (_waterBrands.contains(first)) {
      // «إيلان», «صافي 1.5 لتر», «نستله مياه» — but not «نستله نيدو» or
      // «صافي لبن».
      if (rest.every(_isFiller)) {
        return (type: water.label, variant: null, label: water.label);
      }
      if (next != water) return _unknown;
    } else if (!(_brands.contains(first) && next != null)) {
      return _unknown;
    }
    if (next == null) return _unknown;
    type = next;
    rest = words.sublist(2);
  }
  final found = type;
  if (_strictHeads.contains(first) &&
      !rest.every((w) => _isFiller(w) || _waterBrands.contains(w))) {
    return _unknown;
  }
  final known = (type: found.label, variant: null, label: null);
  if (rest.any(found.not.contains)) return known;
  for (final v in found.variants) {
    if (v.words.any(rest.contains)) {
      return (
        type: found.label,
        variant: v.label,
        label: '${found.label} ${v.label}',
      );
    }
  }
  final plain = (type: found.label, variant: null, label: found.label);
  if (found.open) return plain;
  var left = ' ${rest.join(' ')} ';
  for (final phrase in _words(_rules['brandPhrases'])) {
    left = left.replaceAll(' $phrase ', ' ');
  }
  final nothingUnknown = left
      .split(' ')
      .every(
        (w) =>
            w.isEmpty ||
            _isFiller(w) ||
            found.neutral.contains(w) ||
            _brands.contains(w) ||
            _waterBrands.contains(w),
      );
  return nothingUnknown ? plain : known;
}

/// Whether [word] (normalised) only names the type or the variant of [id].
bool namesProduct(String word, ProductIdentity id) {
  for (final t in _types) {
    if (t.label != id.type) continue;
    if (t.heads.contains(word)) return true;
    return t.variants.any(
      (v) => v.label == id.variant && v.words.contains(word),
    );
  }
  return false;
}

/// Two variants of one type: basmati is not white rice, rumi is not feta.
bool differentVariants(String a, String b) {
  final x = identifyProduct(a);
  final y = identifyProduct(b);
  return x.type != null &&
      x.type == y.type &&
      x.variant != null &&
      y.variant != null &&
      x.variant != y.variant;
}
