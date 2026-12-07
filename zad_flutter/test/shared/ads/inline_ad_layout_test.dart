// A loaded inline banner takes room in the layout (what follows it moves down,
// nothing is drawn over) and is disposed when its screen is popped. The AdMob
// platform side is mocked, so this says nothing about where Android draws the
// native view itself.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
// The plugin's own codecs, so the mocked platform answers what it would.
import 'package:google_mobile_ads/src/ad_instance_manager.dart'
    show AdMessageCodec;
import 'package:google_mobile_ads/src/ump/user_messaging_codec.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/ads/data/ads_sdk.dart';
import 'package:zad/shared/ads/presentation/inline_ad.dart';

void main() {
  final ump = MethodChannel(
    'plugins.flutter.io/google_mobile_ads/ump',
    StandardMethodCodec(UserMessagingCodec()),
  );
  final sdk = MethodChannel(
    'plugins.flutter.io/google_mobile_ads',
    StandardMethodCodec(AdMessageCodec()),
  );

  testWidgets('a loaded banner takes its own room and goes with its route', (
    tester,
  ) async {
    AdsSdk.resetForTest();
    int? adId;
    final disposed = <int>[];
    int idOf(MethodCall call) =>
        (call.arguments as Map<Object?, Object?>)['adId']! as int;
    tester.binding.defaultBinaryMessenger
      ..setMockMethodCallHandler(ump, (call) async {
        return switch (call.method) {
          'ConsentInformation#canRequestAds' => true,
          'ConsentInformation#getConsentStatus' => 1,
          _ => null,
        };
      })
      ..setMockMethodCallHandler(sdk, (call) async {
        switch (call.method) {
          case 'MobileAds#initialize':
            return InitializationStatus(<String, AdapterStatus>{});
          case 'loadBannerAd':
            adId = idOf(call);
          case 'disposeAd':
            disposed.add(idOf(call));
          case 'getAdSize':
            // Taller than a 640dp phone should ever give one banner.
            return const AdSize(width: 360, height: 600);
        }
        return null;
      });
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [adsAllowedProvider.overrideWithValue(true)],
        child: MaterialApp(
          navigatorKey: navigator,
          locale: const Locale('ar'),
          localizationsDelegates: ZadL10n.localizationsDelegates,
          supportedLocales: ZadL10n.supportedLocales,
          home: const Scaffold(body: Text('home')),
        ),
      ),
    );
    unawaited(
      navigator.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: <Widget>[ZadInlineAd(), Text('after the ad')],
              ),
            ),
          ),
        ),
      ),
    );
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final before = tester.getTopLeft(find.text('after the ad')).dy;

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
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    final room = tester.getRect(find.byType(AdWidget));
    expect(room.height, kInlineAdMaxHeight);
    final after = tester.getTopLeft(find.text('after the ad')).dy;
    expect(after - before, greaterThanOrEqualTo(kInlineAdMaxHeight));
    expect(after, greaterThanOrEqualTo(room.bottom));
    expect(disposed, isEmpty);

    navigator.currentState!.pop();
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(AdWidget, skipOffstage: false), findsNothing);
    expect(disposed, <int>[adId!]);
  });
}
