// ADS_POLICY: a reading page ends with one inline banner, a long list carries
// a native ad after the third item and then every sixth, and neither shows
// anything when ads are not allowed (kids mode, child account, paid plan).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/ads/data/ad_reward_preview.dart';
import 'package:zad/shared/ads/presentation/ad_slots.dart';
import 'package:zad/shared/ads/presentation/native_ad.dart';
import 'package:zad/shared/quota/domain/ad_kind.dart';

void main() {
  test('withNativeAds adds an ad after items 3, 9 and 15 only', () {
    final items = <Widget>[
      for (var i = 0; i < 16; i++) SizedBox(key: ValueKey<int>(i)),
    ];
    final out = withNativeAds(items);
    expect(out.length, items.length);
    final withAd = <int>[
      for (var i = 0; i < out.length; i++)
        if (out[i] is Column) i,
    ];
    expect(withAd, <int>[2, 8, 14]);
    expect(identical(out[0], items[0]), isTrue);
  });

  testWidgets('nothing shows for a customer who may not see ads', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [adsAllowedProvider.overrideWithValue(false)],
        child: MaterialApp(
          home: Scaffold(
            body: ListView(
              children: <Widget>[
                withAdAfter(2, const Text('card')),
                const ZadPageEndAd(),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('card'), findsOneWidget);
    expect(find.byType(ZadNativeAd), findsOneWidget);
    // Both render as empty boxes: no ad view, no label.
    expect(find.text('إعلان'), findsNothing);
  });

  test('the text kind: one ad pays ten requests', () {
    expect(AdKind.values, contains(AdKind.text));
    final p = AdRewardPreview.fromJson(const <String, dynamic>{
      'available': true,
      'reward': 0,
      'reward_text': 10,
    });
    expect(p.rewardText, 10);
    expect(
      AdRewardPreview.fromJson(const <String, dynamic>{'available': true})
          .rewardText,
      0,
    );
  });
}
