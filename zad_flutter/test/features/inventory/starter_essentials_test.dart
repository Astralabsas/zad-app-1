// The empty pantry's basics per market, and that what they write is still
// filed, dated and drawn like any other row.

import 'package:flutter_test/flutter_test.dart';
import 'package:zad/features/inventory/domain/starter_essentials.dart';
import 'package:zad/shared/inventory/domain/pantry_categories.dart';
import 'package:zad/shared/inventory/domain/shelf_life.dart';
import 'package:zad/shared/worlds/art/art_item_match.dart';
import 'package:zad/shared/worlds/art/zad_art_kinds.dart';

List<String> _names(String? country) => <String>[
  for (final i in starterEssentials(country)) i.name,
];

const List<String> _egypt = <String>[
  'رز', 'سكر', 'زيت', 'مكرونة', 'شاي', 'لبن', 'جبنة', 'بيض', 'عيش', //
];

void main() {
  test('Turkey starts from Turkish names', () {
    expect(_names('TR'), <String>[
      'Pirinç', 'Bulgur', 'Toz şeker', 'Ayçiçek yağı', 'Makarna', 'Çay', //
      'Süt', 'Peynir', 'Yumurta', 'Ekmek',
    ]);
    expect(_names(' tr '), _names('TR'));
  });

  test('the Levant', () {
    for (final c in <String>['JO', 'LB', 'SY', 'PS']) {
      expect(_names(c), <String>[
        'رز', 'برغل', 'سكر', 'زيت', 'عدس', 'شاي', 'حليب', 'جبنة', 'بيض', //
        'خبز',
      ], reason: c);
    }
  });

  test('the Maghreb', () {
    for (final c in <String>['MA', 'TN', 'DZ']) {
      expect(_names(c), <String>[
        'دقيق', 'سميد', 'سكر', 'زيت', 'شاي', 'حليب', 'جبن', 'بيض', 'خبز', //
      ], reason: c);
    }
  });

  test('Egypt, the Gulf and the fallback are as before', () {
    for (final c in <String?>['EG', 'IQ', 'YE', 'SD', 'LY', null]) {
      expect(_names(c), _egypt, reason: '$c');
    }
    for (final c in <String>['SA', 'AE', 'KW', 'QA', 'BH', 'OM']) {
      expect(_names(c), <String>[
        'رز', 'سكر', 'زيت', 'مكرونة', 'شاي', 'حليب', 'جبن', 'بيض', 'خبز', //
        'تمر',
      ], reason: c);
    }
  });

  test('new names file under their own category with no category stored', () {
    for (final c in <String>['TR', 'JO', 'MA']) {
      for (final i in starterEssentials(c)) {
        // «رز» alone was never in the grocery words; it is not a new name.
        if (i.name == 'رز') continue;
        expect(pantryCategoryOf(null, i.name), i.category, reason: i.name);
      }
    }
  });

  test('new names get a shelf life', () {
    int? days(String n) => guessShelfLifeDays(itemName: n);
    for (final n in <String>[
      'Pirinç', 'Bulgur', 'Toz şeker', 'Ayçiçek yağı', 'Makarna', 'برغل', //
      'سميد', 'عدس', 'دقيق',
    ]) {
      expect(days(n), 180, reason: n);
    }
    expect(days('Süt'), 7);
    expect(days('Peynir'), 7);
    expect(days('Yumurta'), 21);
    expect(days('Ekmek'), 4);
    // Tea has no guess, as «شاي» has none.
    expect(days('Çay'), isNull);
  });

  test('Turkish names are drawn', () {
    expect(productArtFor('Pirinç'), ZadProductArt.rice);
    expect(productArtFor('Ayçiçek yağı'), ZadProductArt.oil);
    expect(productArtFor('Makarna'), ZadProductArt.pasta);
    expect(productArtFor('Çay'), ZadProductArt.coffee);
    expect(productArtFor('Süt'), ZadProductArt.milk);
    expect(productArtFor('Yumurta'), ZadProductArt.eggs);
    expect(productArtFor('Ekmek'), ZadProductArt.bread);
  });

  test('short Turkish words match whole words only', () {
    for (final n in <String>['Sütlaç', 'Çaydanlık', 'Yağmurluk', 'Şekerpare']) {
      expect(pantryCategoryOf(null, n), 'أخرى', reason: n);
      expect(guessShelfLifeDays(itemName: n), isNull, reason: n);
      expect(productArtFor(n), isNull, reason: n);
    }
  });
}
