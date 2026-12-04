// A failed load is tried again after 30 s, 60 s and 120 s and then no more,
// a pending retry dies with the widget, and a loaded ad survives scrolling
// out of its list. The AdMob platform side is mocked.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
// The plugin's own codecs, so the mocked platform answers what it would.
import 'package:google_mobile_ads/src/ad_instance_manager.dart'
    show AdMessageCodec;
import 'package:google_mobile_ads/src/ump/user_messaging_codec.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/ads/data/ads_sdk.dart';
import 'package:zad/shared/ads/presentation/inline_ad.dart';
import 'package:zad/shared/ads/presentation/native_ad.dart';

void main() {
  final ump = MethodChannel(
    'plugins.flutter.io/google_mobile_ads/ump',
    StandardMethodCodec(UserMessagingCodec()),
  );
  final sdk = MethodChannel(
    'plugins.flutter.io/google_mobile_ads',
    StandardMethodCodec(AdMessageCodec()),
  );
  late int loads;
  late int adId;
  late bool loadFails;

  setUp(() {
    AdsSdk.resetForTest();
    loads = 0;
    loadFails = true;
    TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger
      ..setMockMethodCallHandler(ump, (call) async {
        return switch (call.method) {
          'ConsentInformation#canRequestAds' => true,
          'ConsentInformation#getConsentStatus' => 1,
          _ => null,
        };
      })
      ..setMockMethodCallHandler(sdk, (call) async {
        if (call.method == 'MobileAds#initialize') {
          return InitializationStatus(<String, AdapterStatus>{});
        }
        if (call.method == 'loadNativeAd' || call.method == 'loadBannerAd') {
          loads++;
          adId = (call.arguments as Map<Object?, Object?>)['adId']! as int;
          if (loadFails) throw PlatformException(code: 'load');
        }
        return null;
      });
  });

  Future<void> mount(WidgetTester tester, Widget child) => tester.pumpWidget(
    ProviderScope(
      overrides: [adsAllowedProvider.overrideWithValue(true)],
      child: MaterialApp(home: Scaffold(body: child)),
    ),
  );

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.pump();
    }
  }

  for (final (name, ad) in <(String, Widget)>[
    ('native', const ZadNativeAd()),
    ('inline', const ZadInlineAd()),
  ]) {
    testWidgets('$name: retries at 30 s, 60 s, 120 s, then stops', (
      tester,
    ) async {
      await mount(tester, ad);
      await settle(tester);
      expect(loads, 1);
      var expected = 1;
      for (final wait in <int>[30, 60, 120]) {
        await tester.pump(Duration(seconds: wait - 1));
        await settle(tester);
        expect(loads, expected, reason: 'not before $wait s');
        await tester.pump(const Duration(seconds: 1));
        await settle(tester);
        expect(loads, ++expected, reason: 'after $wait s');
      }
      await tester.pump(const Duration(hours: 1));
      await settle(tester);
      expect(loads, 4);
    });

    testWidgets('$name: leaving the screen cancels the retry', (tester) async {
      await mount(tester, ad);
      await settle(tester);
      // A pending timer after this would fail the test by itself.
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(hours: 1));
      expect(loads, 1);
    });
  }

  testWidgets('a loaded native ad survives scrolling away', (tester) async {
    loadFails = false;
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await mount(
      tester,
      ListView(
        controller: scroll,
        children: <Widget>[
          const ZadNativeAd(),
          for (var i = 0; i < 40; i++) const SizedBox(height: 200),
        ],
      ),
    );
    await settle(tester);
    expect(loads, 1);
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      sdk.name,
      sdk.codec.encodeMethodCall(
        MethodCall('onAdEvent', <String, Object?>{
          'adId': adId,
          'eventName': 'onAdLoaded',
        }),
      ),
      (_) {},
    );
    await settle(tester);
    expect(find.byType(AdWidget), findsOneWidget);

    scroll.jumpTo(6000);
    await settle(tester);
    expect(
      find.byType(ZadNativeAd, skipOffstage: false),
      findsOneWidget,
      reason: 'kept alive',
    );
    scroll.jumpTo(0);
    await settle(tester);
    expect(find.byType(AdWidget), findsOneWidget);
    expect(loads, 1, reason: 'not loaded again');
    await tester.pumpWidget(const SizedBox());
  });
}
