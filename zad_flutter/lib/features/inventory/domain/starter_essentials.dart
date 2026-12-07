/// The basics an empty pantry offers in one tap (ZAD_PLAN ١٠.١ slice 5).
///
/// A new account opened «بيتي» to «المخزون فارغ» and one camera button
/// (emulator, 2026-11-12): nothing to start from without a receipt in hand.
/// These are the staples nearly every home in the market keeps, ticked and
/// added together.
///
/// Every field is **data**: the name, unit and category are written to
/// `zad_inventory` as they are and matched on later (CLAUDE.md i18n rule), so
/// they stay in the market's own words — «حليب» and «خبز» in the Gulf, «لبن»
/// and «عيش» in Egypt, Turkish names in Turkey. Units and categories are the
/// stored values everywhere.
library;

/// One staple: what is written to the row.
typedef StarterItem = ({
  String name,
  String unit,
  String category,
  double quantity,
});

// l10n: data-begin
const List<StarterItem> _egypt = <StarterItem>[
  (name: 'رز', unit: 'كيلو', category: 'البقالة', quantity: 1),
  (name: 'سكر', unit: 'كيلو', category: 'البقالة', quantity: 1),
  (name: 'زيت', unit: 'لتر', category: 'البقالة', quantity: 1),
  (name: 'مكرونة', unit: 'كيس', category: 'البقالة', quantity: 1),
  (name: 'شاي', unit: 'علبة', category: 'المشروبات', quantity: 1),
  (name: 'لبن', unit: 'لتر', category: 'الألبان', quantity: 1),
  (name: 'جبنة', unit: 'علبة', category: 'الألبان', quantity: 1),
  (name: 'بيض', unit: 'حبة', category: 'الألبان', quantity: 10),
  (name: 'عيش', unit: 'كيس', category: 'البقالة', quantity: 1),
];

const List<StarterItem> _gulf = <StarterItem>[
  (name: 'رز', unit: 'كيلو', category: 'البقالة', quantity: 1),
  (name: 'سكر', unit: 'كيلو', category: 'البقالة', quantity: 1),
  (name: 'زيت', unit: 'لتر', category: 'البقالة', quantity: 1),
  (name: 'مكرونة', unit: 'كيس', category: 'البقالة', quantity: 1),
  (name: 'شاي', unit: 'علبة', category: 'المشروبات', quantity: 1),
  (name: 'حليب', unit: 'لتر', category: 'الألبان', quantity: 1),
  (name: 'جبن', unit: 'علبة', category: 'الألبان', quantity: 1),
  (name: 'بيض', unit: 'حبة', category: 'الألبان', quantity: 10),
  (name: 'خبز', unit: 'كيس', category: 'البقالة', quantity: 1),
  (name: 'تمر', unit: 'كيلو', category: 'البقالة', quantity: 1),
];

const List<StarterItem> _turkey = <StarterItem>[
  (name: 'Pirinç', unit: 'كيلو', category: 'البقالة', quantity: 1),
  (name: 'Bulgur', unit: 'كيلو', category: 'البقالة', quantity: 1),
  (name: 'Toz şeker', unit: 'كيلو', category: 'البقالة', quantity: 1),
  (name: 'Ayçiçek yağı', unit: 'لتر', category: 'البقالة', quantity: 1),
  (name: 'Makarna', unit: 'كيس', category: 'البقالة', quantity: 1),
  (name: 'Çay', unit: 'علبة', category: 'المشروبات', quantity: 1),
  (name: 'Süt', unit: 'لتر', category: 'الألبان', quantity: 1),
  (name: 'Peynir', unit: 'علبة', category: 'الألبان', quantity: 1),
  (name: 'Yumurta', unit: 'حبة', category: 'الألبان', quantity: 10),
  (name: 'Ekmek', unit: 'كيس', category: 'البقالة', quantity: 1),
];

const List<StarterItem> _levant = <StarterItem>[
  (name: 'رز', unit: 'كيلو', category: 'البقالة', quantity: 1),
  (name: 'برغل', unit: 'كيلو', category: 'البقالة', quantity: 1),
  (name: 'سكر', unit: 'كيلو', category: 'البقالة', quantity: 1),
  (name: 'زيت', unit: 'لتر', category: 'البقالة', quantity: 1),
  (name: 'عدس', unit: 'كيلو', category: 'البقالة', quantity: 1),
  (name: 'شاي', unit: 'علبة', category: 'المشروبات', quantity: 1),
  (name: 'حليب', unit: 'لتر', category: 'الألبان', quantity: 1),
  (name: 'جبنة', unit: 'علبة', category: 'الألبان', quantity: 1),
  (name: 'بيض', unit: 'حبة', category: 'الألبان', quantity: 10),
  (name: 'خبز', unit: 'كيس', category: 'البقالة', quantity: 1),
];

const List<StarterItem> _maghreb = <StarterItem>[
  (name: 'دقيق', unit: 'كيلو', category: 'البقالة', quantity: 1),
  (name: 'سميد', unit: 'كيلو', category: 'البقالة', quantity: 1),
  (name: 'سكر', unit: 'كيلو', category: 'البقالة', quantity: 1),
  (name: 'زيت', unit: 'لتر', category: 'البقالة', quantity: 1),
  (name: 'شاي', unit: 'علبة', category: 'المشروبات', quantity: 1),
  (name: 'حليب', unit: 'لتر', category: 'الألبان', quantity: 1),
  (name: 'جبن', unit: 'علبة', category: 'الألبان', quantity: 1),
  (name: 'بيض', unit: 'حبة', category: 'الألبان', quantity: 10),
  (name: 'خبز', unit: 'كيس', category: 'البقالة', quantity: 1),
];

const Set<String> _gulfMarkets = <String>{'SA', 'AE', 'KW', 'QA', 'BH', 'OM'};
const Set<String> _levantMarkets = <String>{'JO', 'LB', 'SY', 'PS'};
const Set<String> _maghrebMarkets = <String>{'MA', 'TN', 'DZ'};
// l10n: data-end

/// The basics for an account in [country] (ISO alpha-2); Egypt's when the
/// market is not known yet or has no list of its own.
List<StarterItem> starterEssentials(String? country) {
  final code = country?.trim().toUpperCase();
  if (code == 'TR') return _turkey;
  if (_gulfMarkets.contains(code)) return _gulf;
  if (_levantMarkets.contains(code)) return _levant;
  if (_maghrebMarkets.contains(code)) return _maghreb;
  return _egypt;
}
