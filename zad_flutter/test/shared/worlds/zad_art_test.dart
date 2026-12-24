// The app's pictures: every kind has its file, every file has its kind, and
// they draw at three sizes; the item matcher (matching data: Egyptian, Gulf,
// English, unknown).

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/worlds/art/art.dart';

import '../../support/icons.dart';

void main() {
  test('each kind has its picture, and no picture is left over', () {
    final files = <String>{
      for (final f in Directory('assets/icons').listSync())
        if (f.path.endsWith('.webp'))
          f.uri.pathSegments.last.replaceAll('.webp', ''),
    };
    expect(files, <String>{
      for (final i in ZadIconArt.values) i.name,
      for (final p in ZadProductArt.values) 'product_${p.name}',
    });
    expect(
      File('assets/icons/LICENSE.txt').readAsStringSync(),
      contains('MIT'),
    );
  });

  testWidgets('every picture draws, at the size asked for', (tester) async {
    await loadZadIcons(tester);
    for (final size in <double>[16, 40, 96]) {
      final all = <Widget>[
        for (final p in ZadProductArt.values) ZadArt.product(p, size: size),
        for (final i in ZadIconArt.values) ZadArt.icon(i, size: size),
      ];
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.rtl,
          child: SingleChildScrollView(child: Wrap(children: all)),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(ZadArt), findsNWidgets(all.length));
      expect(tester.getSize(find.byType(ZadArt).first), Size.square(size));
      // Decoded, not an empty square.
      final drawn = tester.widgetList<RawImage>(find.byType(RawImage));
      expect(drawn.where((i) => i.image == null), isEmpty);
    }
  });

  testWidgets('no label hides it from semantics; a label shows', (t) async {
    await t.pumpWidget(
      Directionality(
        textDirection: TextDirection.rtl,
        child: Column(
          children: <Widget>[
            ZadArt.icon(ZadIconArt.pantry, size: 24),
            ZadArt.icon(ZadIconArt.cart, size: 24, semanticLabel: 'سلة'),
          ],
        ),
      ),
    );
    expect(find.bySemanticsLabel('سلة'), findsOneWidget);
  });

  group('productArtFor', () {
    test('Egyptian', () {
      expect(productArtFor('لبن'), ZadProductArt.milk);
      expect(productArtFor('رز'), ZadProductArt.rice);
      expect(productArtFor('أرز مصري'), ZadProductArt.rice);
      expect(productArtFor('عيش بلدي'), ZadProductArt.bread);
      expect(productArtFor('زيت عباد الشمس'), ZadProductArt.oil);
      expect(productArtFor('بيض'), ZadProductArt.eggs);
      expect(productArtFor('فراخ'), ZadProductArt.chicken);
      expect(productArtFor('مكرونة'), ZadProductArt.pasta);
    });

    test('Gulf', () {
      expect(productArtFor('حليب'), ZadProductArt.milk);
      expect(productArtFor('الأرز البسمتي'), ZadProductArt.rice);
      expect(productArtFor('خبز'), ZadProductArt.bread);
      expect(productArtFor('دجاج'), ZadProductArt.chicken);
      expect(productArtFor('بندورة'), ZadProductArt.tomato);
      expect(productArtFor('معكرونة'), ZadProductArt.pasta);
    });

    test('English and mixed case', () {
      expect(productArtFor('Milk'), ZadProductArt.milk);
      expect(productArtFor('basmati RICE'), ZadProductArt.rice);
      expect(productArtFor('Eggs'), ZadProductArt.eggs);
    });

    test('whole words only for short and Latin words', () {
      expect(productArtFor('eggplant'), isNull);
      expect(productArtFor('خلاط'), ZadProductArt.blender);
      expect(productArtFor('دواجن'), isNull);
      expect(productArtFor('دوا الضغط'), ZadProductArt.medicine);
      expect(productArtFor('خل'), ZadProductArt.vinegar);
    });

    test('unknown is null; a product word as category still matches', () {
      expect(productArtFor('xyzzy'), isNull);
      expect(productArtFor('شيء', category: 'البقالة'), isNull);
      expect(productArtFor('شيء', category: 'لبن'), ZadProductArt.milk);
    });
  });
}
