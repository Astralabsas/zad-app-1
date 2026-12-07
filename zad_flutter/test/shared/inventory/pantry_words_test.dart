// A stored pantry unit reads in the reader's language, and the word rules
// tell «شاي أخضر» from greens, know «رز», and know a few more Turkish words.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/inventory/domain/pantry_categories.dart';
import 'package:zad/shared/inventory/domain/receipt_intake.dart';
import 'package:zad/shared/inventory/domain/shelf_life.dart';
import 'package:zad/shared/inventory/presentation/quantity_text.dart';

Future<List<String>> _read(
  WidgetTester tester,
  Locale locale,
  List<String?> units,
) async {
  late List<String> out;
  await tester.pumpWidget(
    MaterialApp(
      key: UniqueKey(),
      locale: locale,
      supportedLocales: ZadL10n.supportedLocales,
      localizationsDelegates: ZadL10n.localizationsDelegates,
      home: Builder(
        builder: (c) {
          out = <String>[for (final u in units) quantityText(c, 2, u)];
          return const SizedBox();
        },
      ),
    ),
  );
  await tester.pumpAndSettle();
  return out;
}

void main() {
  testWidgets('stored units read in the reader language', (tester) async {
    const units = <String?>[
      'كيلو', 'لتر', 'حبة', 'كيس', 'علبة', 'قطعة', 'ربطة', null, //
    ];
    expect(await _read(tester, const Locale('tr'), units), <String>[
      '2 kg', '2 litre', '2 adet', '2 poşet', '2 kutu', '2 adet', //
      '2 ربطة', '2',
    ]);
    expect(await _read(tester, const Locale('en'), units), <String>[
      '2 kg', '2 L', '2 pcs', '2 bag', '2 box', '2 pcs', '2 ربطة', '2', //
    ]);
    for (final ar in const <Locale>[Locale('ar'), Locale('ar', 'SA')]) {
      expect(await _read(tester, ar, units), <String>[
        '2 كيلو', '2 لتر', '2 حبة', '2 كيس', '2 علبة', '2 قطعة', //
        '2 ربطة', '2',
      ]);
    }
  });

  test('green tea is a drink, greens stay vegetables', () {
    expect(pantryCategoryOf(null, 'شاي أخضر'), 'المشروبات');
    expect(pantryCategoryOf(null, 'الشاي الأخضر'), 'المشروبات');
    expect(pantryCategoryOf(null, 'تفاح اخضر'), 'الفواكه');
    expect(guessShelfLifeDays(itemName: 'شاي أخضر'), isNull);
    for (final n in <String>[
      'خضروات', 'الخضروات', 'خضرة', 'خضار مشكل', 'فاصوليا خضراء', //
      'بصل أخضر', 'فلفل أخضر',
    ]) {
      expect(pantryCategoryOf(null, n), 'الخضار', reason: n);
    }
    expect(guessShelfLifeDays(itemName: 'خضروات'), 5);
    expect(guessShelfLifeDays(itemName: 'فاصوليا خضراء'), 5);
  });

  test('«رز» alone is grocery, «كرز» is not rice', () {
    for (final n in <String>['رز', 'الرز', 'رز بسمتي']) {
      expect(pantryCategoryOf(null, n), 'البقالة', reason: n);
    }
    expect(pantryCategoryOf(null, 'كرز'), 'أخرى');
    expect(pantryCategoryOf(null, 'خرز'), 'أخرى');
  });

  test('«رز», «أرز» and «الأرز» are one item on a receipt', () {
    for (final (a, b) in <(String, String)>[
      ('رز', 'أرز'),
      ('رز', 'الأرز'),
      ('الرز', 'ارز'),
      ('رز بسمتي', 'أرز بسمتي'),
    ]) {
      expect(itemNamesMatch(a, b), isTrue, reason: '$a / $b');
    }
    expect(itemNamesMatch('رز', 'كرز'), isFalse);
    expect(itemNamesMatch('رز', 'خل'), isFalse);
    expect(itemNamesMatch('أرز بسمتي', 'رز مصري'), isFalse);
  });

  test('more Turkish words are filed and dated, whole words only', () {
    const words = <String, (String, int)>{
      'Yoğurt': ('الألبان', 7),
      'Tereyağı': ('الألبان', 7),
      'Un': ('البقالة', 180),
      'Tuz': ('البقالة', 180),
      'Salça': ('البقالة', 180),
      'Zeytin': ('البقالة', 180),
    };
    for (final MapEntry(key: n, value: (category, days)) in words.entries) {
      expect(pantryCategoryOf(null, n), category, reason: n);
      expect(guessShelfLifeDays(itemName: n), days, reason: n);
    }
    for (final n in <String>['Unutma', 'Tuzluk', 'Zeytinlik']) {
      expect(pantryCategoryOf(null, n), 'أخرى', reason: n);
      expect(guessShelfLifeDays(itemName: n), isNull, reason: n);
    }
  });
}
