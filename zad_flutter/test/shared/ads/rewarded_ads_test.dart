// 6.2 — Rewarded ads: SSV verification guard (local callback alone never
// grants when ssvRequired is active) and explicit Ad disclosure on CTAs.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/ads/data/ad_reward_preview.dart';
import 'package:zad/shared/ads/data/rewarded_ads.dart';
import 'package:zad/shared/ads/presentation/watch_ad_button.dart';
import 'package:zad/shared/auth/application/session_controller.dart';
import 'package:zad/shared/companion/application/game_round.dart';
import 'package:zad/shared/companion/domain/game_stats.dart';
import 'package:zad/shared/companion/domain/zad_game.dart';
import 'package:zad/shared/companion/presentation/game_end_card.dart';
import 'package:zad/shared/quota/domain/ad_kind.dart';

class _SignedIn extends SessionController {
  @override
  String? build() => 'user-ssv';
}

class _StubAds implements RewardedAds {
  new(this.outcome);

  final RewardedOutcome outcome;
  int watchCalls = 0;

  @override
  Future<void> preload() async {}

  @override
  Future<RewardedOutcome> watch({required String userId, AdKind? kind}) async {
    watchCalls++;
    return outcome;
  }
}

class _StubPreview implements AdRewardPreviewRemote {
  @override
  Future<AdRewardPreview?> preview({AdKind? kind}) async =>
      const AdRewardPreview(available: true, reward: 3);
}

void main() {
  group('guardRewardedOutcome SSV enforcement (6.2)', () {
    test(
      'local callback alone never grants when ssvRequired is active',
      () async {
      final noVerifier = await guardRewardedOutcome(
        localEarned: true,
        userId: 'user-1',
        ssvRequired: true,
      );
      expect(noVerifier, RewardedOutcome.unverified);

      final denied = await guardRewardedOutcome(
        localEarned: true,
        userId: 'user-1',
        kind: AdKind.chat,
        ssvRequired: true,
        verifySsv: ({required userId, kind}) async => false,
      );
      expect(denied, RewardedOutcome.unverified);

      final failed = await guardRewardedOutcome(
        localEarned: true,
        userId: 'user-1',
        ssvRequired: true,
        verifySsv: ({required userId, kind}) async =>
            throw StateError('network'),
      );
      expect(failed, RewardedOutcome.unverified);
    });

    test('grants only after SSV verifier confirms true', () async {
      String? checkedUser;
      AdKind? checkedKind;
      final ok = await guardRewardedOutcome(
        localEarned: true,
        userId: ' user-42 ',
        kind: AdKind.scan,
        ssvRequired: true,
        verifySsv: ({required userId, kind}) async {
          checkedUser = userId;
          checkedKind = kind;
          return true;
        },
      );
      expect(ok, RewardedOutcome.earned);
      expect(checkedUser, 'user-42');
      expect(checkedKind, AdKind.scan);
    });

    test('rejects blank userId and passes dismissed through', () async {
      var called = false;
      final blank = await guardRewardedOutcome(
        localEarned: true,
        userId: '   ',
        ssvRequired: false,
        verifySsv: ({required userId, kind}) async {
          called = true;
          return true;
        },
      );
      expect(blank, RewardedOutcome.unverified);
      expect(called, isFalse);

      final dismissed = await guardRewardedOutcome(
        localEarned: false,
        userId: 'user-1',
        ssvRequired: true,
        verifySsv: ({required userId, kind}) async {
          called = true;
          return true;
        },
      );
      expect(dismissed, RewardedOutcome.dismissed);
      expect(called, isFalse);
    });
  });

  group('SsvGuardedRewardedAds', () {
    test('blocks local earned without SSV confirmation', () async {
      final inner = _StubAds(RewardedOutcome.earned);
      final guarded = SsvGuardedRewardedAds(
        inner: inner,
        verifySsv: ({required userId, kind}) async => false,
      );
      expect(
        await guarded.watch(userId: 'user-1', kind: AdKind.voice),
        RewardedOutcome.unverified,
      );
      expect(inner.watchCalls, 1);
    });

    test('confirms earned when SSV returns true', () async {
      final inner = _StubAds(RewardedOutcome.earned);
      final guarded = SsvGuardedRewardedAds(
        inner: inner,
        verifySsv: ({required userId, kind}) async => userId == 'user-1',
      );
      expect(
        await guarded.watch(userId: 'user-1'),
        RewardedOutcome.earned,
      );
    });

    test('refuses blank userId before invoking inner ad', () async {
      final inner = _StubAds(RewardedOutcome.earned);
      final guarded = SsvGuardedRewardedAds(
        inner: inner,
        verifySsv: ({required userId, kind}) async => true,
      );
      expect(await guarded.watch(userId: '  '), RewardedOutcome.unavailable);
      expect(inner.watchCalls, 0);
    });
  });

  group('explicit Ad disclosure on rewarded CTAs (6.2)', () {
    testWidgets(
      'WatchAdButton shows explicit Ad badge and refuses unverified grant',
      (tester) async {
        var earnedCalls = 0;
        final guarded = SsvGuardedRewardedAds(
          inner: _StubAds(RewardedOutcome.earned),
          verifySsv: ({required userId, kind}) async => false,
        );
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sessionControllerProvider.overrideWith(_SignedIn.new),
              adsAllowedProvider.overrideWithValue(true),
              rewardedAdsProvider.overrideWithValue(guarded),
              adRewardPreviewRemoteProvider.overrideWithValue(_StubPreview()),
            ],
            child: MaterialApp(
              home: Directionality(
                textDirection: TextDirection.rtl,
                child: Scaffold(
                  body: WatchAdButton(
                    label: 'Custom CTA',
                    onEarned: () => earnedCalls++,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(
          find.byKey(const ValueKey<String>('watch-ad-disclosure')),
          findsOneWidget,
        );
        expect(find.text('إعلان'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey<String>('watch-ad')));
        await tester.pump();
        expect(earnedCalls, 0);
        expect(
          find.byKey(const ValueKey<String>('watch-ad-note')),
          findsOneWidget,
        );
      },
    );

    testWidgets('GameEndCard continue CTA includes explicit Ad badge', (
      tester,
    ) async {
      final container = ProviderContainer(
        overrides: [adsAllowedProvider.overrideWithValue(false)],
      );
      addTearDown(container.dispose);
      final round = GameRound(container.read, ZadGame.zadoRun);
      addTearDown(round.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: SingleChildScrollView(
                child: GameEndCard(
                  round: round,
                  stats: const GameStats(),
                  today: '2026-12-18',
                  title: 'Done',
                  newBest: false,
                  adsAllowed: true,
                  onContinue: () {},
                  onAgain: () {},
                  onLeave: () {},
                ),
              ),
            ),
          ),
        ),
      );

      final badge = find.byKey(
        const ValueKey<String>('game-continue-ad-badge'),
      );
      expect(badge, findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey<String>('game-continue')),
          matching: find.text('إعلان'),
        ),
        findsOneWidget,
      );
    });
  });
}
