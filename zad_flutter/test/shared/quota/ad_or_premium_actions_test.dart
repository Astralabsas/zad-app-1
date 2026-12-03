// Owner 1/12: with an AI request, «شاهد إعلان وخد محاولة» and «اشترك
// بريميوم» sit side by side; a subscriber and kids mode get no ad, and kids
// mode sells nothing; the ad plays on the tap only.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/ads/data/ad_reward_preview.dart';
import 'package:zad/shared/ads/data/rewarded_ads.dart';
import 'package:zad/shared/auth/application/session_controller.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/quota/application/attempts_balance_provider.dart';
import 'package:zad/shared/quota/domain/ad_kind.dart';
import 'package:zad/shared/quota/domain/attempts_balance.dart';
import 'package:zad/shared/quota/presentation/ad_or_premium_actions.dart';

class _SignedIn extends SessionController {
  @override
  String? build() => 'user-1';
}

class _Ads implements RewardedAds {
  int watched = 0;

  @override
  Future<void> preload() async {}

  @override
  Future<RewardedOutcome> watch({required String userId, AdKind? kind}) async {
    watched++;
    return RewardedOutcome.dismissed;
  }
}

class _Preview implements AdRewardPreviewRemote {
  @override
  Future<AdRewardPreview?> preview({AdKind? kind}) async =>
      const AdRewardPreview(available: true, reward: 5);
}

const _watch = ValueKey<String>('watch-ad');
const _premium = ValueKey<String>('ad-or-premium-subscribe');

Future<_Ads> _pump(
  WidgetTester tester, {
  String tier = 'free',
  bool ads = true,
  bool kids = false,
  Widget child = const AdOrPremiumActions(),
  double width = 360,
  double scale = 1,
}) async {
  tester.view
    ..physicalSize = Size(width, 640)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final rewarded = _Ads();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sessionControllerProvider.overrideWith(_SignedIn.new),
        adsAllowedProvider.overrideWithValue(ads),
        kidsModeActiveProvider.overrideWithValue(kids),
        rewardedAdsProvider.overrideWithValue(rewarded),
        adRewardPreviewRemoteProvider.overrideWithValue(_Preview()),
        attemptsBalanceProvider.overrideWith(
          (ref) async => AttemptsBalance(
            tier: tier,
            left: 0,
            perCycle: 20,
            nextRefillAt: null,
            adsEnabled: ads,
          ),
        ),
      ],
      child: MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(
            size: Size(width, 640),
            textScaler: TextScaler.linear(scale),
          ),
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: child,
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
  return rewarded;
}

void main() {
  testWidgets('free: the card over the plans, the ad only on a tap', (
    tester,
  ) async {
    var plans = 0;
    ZadScreens.showPaywallScreen = (_) async => plans++;
    final ads = await _pump(tester);
    expect(find.text('اشترك بريميوم'), findsOneWidget);
    final watch = tester.getRect(find.byKey(_watch));
    final premium = tester.getRect(find.byKey(_premium));
    expect(watch.overlaps(premium), isFalse);
    expect(premium.top, greaterThan(watch.bottom));
    expect(ads.watched, 0);

    await tester.tap(find.byKey(_premium));
    expect(plans, 1);
    expect(ads.watched, 0);
    await tester.tap(find.byKey(_watch));
    await tester.pump();
    expect(ads.watched, 1);
  });

  testWidgets('large text: stacked, nothing overflows', (tester) async {
    await _pump(tester, scale: 1.3, width: 320);
    final watch = tester.getRect(find.byKey(_watch));
    final premium = tester.getRect(find.byKey(_premium));
    expect(premium.top, greaterThan(watch.bottom));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a subscriber: no ad, no pitch unless the caller has one', (
    tester,
  ) async {
    await _pump(tester, tier: 'plus', ads: false);
    expect(find.byKey(_watch), findsNothing);
    expect(find.byKey(_premium), findsNothing);

    await _pump(
      tester,
      tier: 'plus',
      ads: false,
      child: const AdOrPremiumActions(paidLabel: 'plans'),
    );
    expect(find.byKey(_watch), findsNothing);
    expect(find.text('plans'), findsOneWidget);
  });

  testWidgets('kids mode: nothing', (tester) async {
    await _pump(tester, ads: false, kids: true);
    expect(find.byKey(_watch), findsNothing);
    expect(find.byKey(_premium), findsNothing);
  });

  testWidgets('where an ad cannot help: the plans alone', (tester) async {
    await _pump(tester, child: const AdOrPremiumActions(watchAd: false));
    expect(find.byKey(_watch), findsNothing);
    expect(find.byKey(_premium), findsOneWidget);
  });
}
