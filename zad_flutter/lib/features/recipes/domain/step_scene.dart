/// What a recipe step is doing, read from its own words (Arabic, English or
/// Turkish), so cooking mode can draw the matching scene. Display only: the
/// step is shown as written and nothing is stored.
library;

/// The fixed set of scenes.
enum CookAction {
  /// Washing.
  wash,

  /// Cutting, peeling, grating.
  chop,

  /// Kneading or rolling dough.
  knead,

  /// Mixing or whisking.
  stir,

  /// Adding or pouring.
  pour,

  /// Frying or browning in a pan.
  fry,

  /// Boiling or simmering.
  boil,

  /// In the oven or on the grill.
  bake,

  /// Waiting, chilling, marinating.
  rest,

  /// Plating and serving.
  serve,

  /// Nothing recognised.
  other,
}

// l10n: data-begin
// A word of the step starting with one of these names the action.
const Map<CookAction, List<String>> _stems = <CookAction, List<String>>{
  CookAction.wash: <String>['اغسل', 'نغسل', 'غسل', 'wash', 'rinse', 'yıka'],
  CookAction.chop: <String>[
    'قطع', 'تقطيع', 'نقطع', 'افرم', 'فرم', 'نفرم', 'شرح', 'قشر', 'ابشر', //
    'chop', 'slice', 'dice', 'mince', 'cut', 'peel', 'grate',
    'doğra', 'dilimle', 'rendele', 'soy',
  ],
  CookAction.knead: <String>[
    'اعجن', 'نعجن', 'عجن', 'افرد', 'knead', 'roll', 'yoğur', //
  ],
  CookAction.stir: <String>[
    'قلب', 'نقلب', 'تقليب', 'اخلط', 'نخلط', 'خلط', 'حرك', 'اخفق', 'خفق', //
    'stir', 'mix', 'whisk', 'beat', 'combine', 'toss',
    'karıştır', 'çırp',
  ],
  CookAction.pour: <String>[
    'ضيف', 'اضف', 'نضيف', 'زود', 'صب', 'اسكب', 'pour', 'add', 'drizzle', //
    'ekle', 'dök', 'ilave',
  ],
  CookAction.fry: <String>[
    'اقلي', 'نقلي', 'قلي', 'حمر', 'تحمير', 'نحمر', 'شوح', 'تشويح', //
    'fry', 'saut', 'sear', 'brown', 'kızart', 'kavur', 'sote',
  ],
  CookAction.boil: <String>[
    'اسلق', 'نسلق', 'سلق', 'يغلي', 'تغلي', 'غلي', 'اغلي', //
    'boil', 'simmer', 'steam', 'poach', 'haşla', 'kayna',
  ],
  CookAction.bake: <String>[
    'فرن', 'اخبز', 'نخبز', 'خبز', 'اشوي', 'نشوي', 'مشوي', 'شوايه', //
    'bake', 'oven', 'roast', 'grill', 'broil', 'fırın', 'ızgara',
  ],
  CookAction.rest: <String>[
    'يرتاح', 'ترتاح', 'يبرد', 'تبرد', 'تلاجه', 'ثلاجه', 'انتظر', 'تبل', //
    'chill', 'refrigerat', 'marinat', 'cool', 'wait', 'resting',
    'dinlen', 'beklet', 'buzdolab', 'soğu',
  ],
  CookAction.serve: <String>[
    'قدم', 'تقديم', 'نقدم', 'زين', 'اغرف', 'serve', 'garnish', 'plate', //
    'servis', 'süsle',
  ],
};

// Words that only say «on the heat»: used when nothing more specific is said.
const List<String> _heat = <String>[
  'نار', 'اطبخ', 'نطبخ', 'يستوي', 'تستوي', 'cook', 'heat', 'pişir', 'ocak', //
];

// Words that look like a stem and are not one.
const Set<String> _not = <String>{
  'قلبك', 'خبزه', 'خبز', 'soya', 'soy', 'cooled', 'platter', //
};

String _fold(String s) => s
    .replaceAll('İ', 'i')
    .toLowerCase()
    .replaceAll(RegExp('[ً-ْـ]'), '')
    .replaceAll(RegExp('[أإآ]'), 'ا')
    .replaceAll('ة', 'ه')
    .replaceAll('ى', 'ي');

// The word, and the word without «و/ف» and the article.
List<String> _forms(String word) {
  final out = <String>[word];
  var w = word;
  if (w.length > 3 && (w.startsWith('و') || w.startsWith('ف'))) {
    w = w.substring(1);
    out.add(w);
  }
  for (final p in const <String>['بال', 'ال', 'لل']) {
    if (w.startsWith(p) && w.length - p.length >= 2) {
      out.add(w.substring(p.length));
    }
  }
  return out;
}
// l10n: data-end

/// The action of [step]: the first word that names one wins.
CookAction cookActionFor(String step) {
  final words = _fold(step)
      .split(RegExp(r'[^\p{L}\p{M}]+', unicode: true))
      .where((w) => w.isNotEmpty)
      .map(_forms)
      .toList();
  bool starts(List<String> forms, List<String> stems) => forms.any(
    (f) => !_not.contains(f) && stems.any((s) => f.startsWith(_fold(s))),
  );
  for (final forms in words) {
    for (final entry in _stems.entries) {
      if (starts(forms, entry.value)) return entry.key;
    }
  }
  return words.any((f) => starts(f, _heat))
      ? CookAction.boil
      : CookAction.other;
}

/// The YouTube cover of the recipe's own video, or null. The only photograph
/// cooking mode shows: a searched stock photo is not this dish.
String? sourceCover(String? sourceUrl) {
  final id = RegExp(
    r'^https://(?:www\.)?(?:youtube\.com/(?:watch\?v=|shorts/)|youtu\.be/)'
    r'([\w-]{6,20})',
  ).firstMatch(sourceUrl ?? '')?.group(1);
  return id == null ? null : 'https://i.ytimg.com/vi/$id/hqdefault.jpg';
}
