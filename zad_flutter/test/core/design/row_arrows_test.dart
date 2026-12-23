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
    testWidgets('a row arrow points right in $language', (tester) async {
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
      // The right-pointing glyph, and nothing flips it.
      expect(
        ZadIcons.rowChevron.codePoint,
        Icons.chevron_right_rounded.codePoint,
      );
      expect(ZadIcons.rowChevron.matchTextDirection, isFalse);
      expect(ZadIcons.rowArrow.codePoint, Icons.arrow_forward.codePoint);
      expect(ZadIcons.rowArrow.matchTextDirection, isFalse);
      expect(
        find.descendant(of: arrow, matching: find.byType(Transform)),
        findsNothing,
      );
    });
  }
}
