import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
import 'package:zad/shared/worlds/art/zad_art_kinds.dart';
import 'package:zad/shared/worlds/world_group.dart';

void main() {
  for (final direction in <TextDirection>[
    TextDirection.rtl,
    TextDirection.ltr,
  ]) {
    final language = direction == TextDirection.rtl ? 'ar' : 'en';
    testWidgets('a row arrow points forward in $language', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: direction,
            child: Scaffold(
              body: ZadWorldMenuRow(
                art: ZadIconArt.pin,
                title: 'row',
                color: Colors.blue,
                onTap: () {},
              ),
            ),
          ),
        ),
      );
      final arrow = find.byIcon(ZadIcons.rowChevron);
      expect(arrow, findsOneWidget);
      // Right-pointing glyphs that Flutter mirrors itself, once, in Arabic.
      expect(ZadIcons.rowChevron, Icons.chevron_right_rounded);
      expect(ZadIcons.rowChevron.matchTextDirection, isTrue);
      expect(ZadIcons.rowArrow, Icons.arrow_forward);
      expect(ZadIcons.rowArrow.matchTextDirection, isTrue);
      final flips = tester.widgetList<Transform>(
        find.descendant(of: arrow, matching: find.byType(Transform)),
      );
      expect(flips, hasLength(direction == TextDirection.rtl ? 1 : 0));
      if (direction == TextDirection.rtl) {
        expect(flips.single.transform.storage.first, -1);
      }
    });
  }
}
