// An inline banner reserves its real height in the layout and is capped, so a
// 360x640 phone never gives ~40% of the screen to one ad (QA 2026-12-07).

import 'package:flutter_test/flutter_test.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:zad/shared/ads/presentation/inline_ad.dart';

void main() {
  test('the request is capped, not "up to the screen height"', () {
    final size = inlineAdSizeFor(360);
    expect(size, isA<InlineAdaptiveSize>());
    expect((size as InlineAdaptiveSize).maxHeight, kInlineAdMaxHeight);
    expect(size.width, 360);
  });

  test('the room is the ad height, never above the cap', () {
    expect(inlineAdHeight(100), 100);
    expect(inlineAdHeight(250), 250);
    expect(inlineAdHeight(640), 250);
    expect(inlineAdHeight(0), 1);
  });
}
