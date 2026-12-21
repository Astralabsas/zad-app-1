// Proves every AdMob format loads on the cloud emulator, with the unit ids a
// debug build picks (Google's test units, never ours). One line per type:
// «ZADADS|type|PASS|» or «ZADADS|type|FAIL|error». Loads only, never taps.
// Reports, never gates (the workflow step is continue-on-error). Cloud only.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:integration_test/integration_test.dart';
import 'package:zad/shared/ads/data/ads_sdk.dart';
import 'package:zad/shared/ads/data/app_open_ads.dart';
import 'package:zad/shared/ads/data/interstitial_ads.dart';
import 'package:zad/shared/ads/data/rewarded_ads.dart';
import 'package:zad/shared/ads/presentation/inline_ad.dart';
import 'package:zad/shared/ads/presentation/native_ad.dart';

const String _testPub = 'ca-app-pub-3940256099942544';
const Duration _wait = Duration(seconds: 30);

void _line(String type, String status, [String detail = '']) =>
    debugPrintSynchronously('ZADADS|$type|$status|$detail');

/// Runs [load] (which completes with null on success or an error text).
Future<void> _check(
  String type,
  String unit,
  Future<String?> Function(Completer<String?> done) load,
) async {
  try {
    if (!unit.startsWith(_testPub)) {
      _line(type, 'FAIL', 'not a Google test unit: $unit');
      return;
    }
    final done = Completer<String?>();
    await load(done);
    final err = await done.future.timeout(
      _wait,
      onTimeout: () => 'timeout after 30s',
    );
    _line(type, err == null ? 'PASS' : 'FAIL', err ?? '');
  } on Object catch (e) {
    _line(type, 'FAIL', '$e'.replaceAll('\n', ' '));
  }
}

String _why(LoadAdError e) =>
    'code ${e.code}: ${e.message}'.replaceAll('\n', ' ');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('every ad format loads a test ad', (tester) async {
    // Same call the app makes before any ad (consent update, then the SDK).
    final ready = await AdsSdk.prepare(askConsent: false);
    if (!ready) {
      for (final t in [
        'app_open',
        'interstitial',
        'rewarded',
        'native',
        'banner',
      ]) {
        _line(
          t,
          'FAIL',
          'AdsSdk.prepare returned false (consent or SDK start)',
        );
      }
      return;
    }
    final ads = <Ad>[];

    await _check('app_open', appOpenAdUnit, (done) async {
      await AppOpenAd.load(
        adUnitId: appOpenAdUnit,
        request: const AdRequest(),
        adLoadCallback: AppOpenAdLoadCallback(
          onAdLoaded: (ad) {
            ads.add(ad);
            done.complete(null);
          },
          onAdFailedToLoad: (e) => done.complete(_why(e)),
        ),
      );
      return null;
    });
    await _check('interstitial', interstitialAdUnit, (done) async {
      await InterstitialAd.load(
        adUnitId: interstitialAdUnit,
        request: const AdRequest(),
        adLoadCallback: InterstitialAdLoadCallback(
          onAdLoaded: (ad) {
            ads.add(ad);
            done.complete(null);
          },
          onAdFailedToLoad: (e) => done.complete(_why(e)),
        ),
      );
      return null;
    });
    await _check('rewarded', rewardedAdUnit, (done) async {
      await RewardedAd.load(
        adUnitId: rewardedAdUnit,
        request: const AdRequest(),
        rewardedAdLoadCallback: RewardedAdLoadCallback(
          onAdLoaded: (ad) {
            ads.add(ad);
            done.complete(null);
          },
          onAdFailedToLoad: (e) => done.complete(_why(e)),
        ),
      );
      return null;
    });
    await _check('native', nativeAdUnit, (done) async {
      await NativeAd(
        adUnitId: nativeAdUnit,
        request: const AdRequest(),
        nativeTemplateStyle: NativeTemplateStyle(
          templateType: TemplateType.small,
        ),
        listener: NativeAdListener(
          onAdLoaded: (ad) {
            ads.add(ad);
            done.complete(null);
          },
          onAdFailedToLoad: (ad, e) {
            unawaited(ad.dispose());
            done.complete(_why(e));
          },
        ),
      ).load();
      return null;
    });
    await _check('banner', inlineAdUnit, (done) async {
      await BannerAd(
        adUnitId: inlineAdUnit,
        size: AdSize.banner,
        request: const AdRequest(),
        listener: BannerAdListener(
          onAdLoaded: (ad) {
            ads.add(ad);
            done.complete(null);
          },
          onAdFailedToLoad: (ad, e) {
            unawaited(ad.dispose());
            done.complete(_why(e));
          },
        ),
      ).load();
      return null;
    });

    for (final a in ads) {
      await a.dispose();
    }
  }, timeout: const Timeout(Duration(minutes: 5)));
}
