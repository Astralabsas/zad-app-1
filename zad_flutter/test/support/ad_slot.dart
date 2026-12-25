import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/ads/presentation/inline_ad.dart';

/// Exactly one inline slot on the page; it only asks for room (and so for an
/// ad) when ads are allowed.
void expectOneAdSlot({required bool allowed}) {
  expect(find.byType(ZadInlineAd), findsOneWidget);
  expect(
    find.descendant(
      of: find.byType(ZadInlineAd),
      matching: find.byType(LayoutBuilder),
    ),
    allowed ? findsOneWidget : findsNothing,
  );
}
