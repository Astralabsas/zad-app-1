import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/ads/data/rewarded_ads.dart';
import 'package:zad/shared/companion/application/game_round.dart';
import 'package:zad/shared/companion/data/game_reward_remote.dart';
import 'package:zad/shared/companion/domain/zad_game.dart';
import 'package:zad/shared/quota/domain/ad_kind.dart';

import 'games_kit.dart';

void main() {
  group('GameRewardRepository', () {
    test('granted: what the server gave and what is left', () async {
      final client = FakeRewardClient();
      final g = await GameRewardRepository(client).report('ball', 14);
      expect(g!.granted, 5);
      expect(g.remaining, 20);
      expect(g.capped, isFalse);
      expect(client.calls.single, <String, Object?>{
        'p_game': 'ball',
        'p_score': 14,
        'p_doubled': false,
      });
    });

    test('capped: nothing granted, nothing left today', () async {
      final client = FakeRewardClient()
        ..answer = (_) => <String, Object?>{'granted': 0, 'remaining': 0};
      final g = await GameRewardRepository(client).report('zado_run', 90);
      expect(g!.capped, isTrue);
    });

    test('doubled is sent through', () async {
      final client = FakeRewardClient();
      await GameRewardRepository(client)
          .report('star_catch', 70, doubled: true);
      expect(client.calls.single['p_doubled'], isTrue);
    });

    test(
      'offline or unreadable: null, nothing thrown, nothing queued',
      () async {
        final client = FakeRewardClient()..answer = null;
        expect(await GameRewardRepository(client).report('ball', 1), isNull);
        client.answer = (_) => 'nope';
        expect(await GameRewardRepository(client).report('ball', 1), isNull);
      },
    );
  });

  group('GameRound', () {
    test('records locally, reports once, shows the grant', () async {
      final w = GamesWorld();
      final c = await w.container();
      final round = GameRound(c.read, ZadGame.zadoSort)..end(120);
      await round.claim();
      await round.claim();
      expect(w.client.calls, hasLength(1));
      expect(round.grant!.granted, 5);
      expect(round.score, 120);
    });

    test('doubling: an ad, then the call again with doubled', () async {
      final w = GamesWorld();
      final c = await w.container();
      final round = GameRound(c.read, ZadGame.ball)..end(10);
      // The server's double call returns only the extra (base 0).
      w.client.answer = (p) => <String, Object?>{
        'granted': 5,
        'doubled': p['p_doubled'] == true,
        'remaining': p['p_doubled'] == true ? 10 : 15,
      };
      await round.doubleSeeds();
      expect(w.ads.watched, 1);
      expect(w.client.calls.map((e) => e['p_doubled']), <bool>[false, true]);
      expect(round.doubled, isTrue);
      expect(round.grant!.granted, 10);
      expect(round.grant!.remaining, 10);
      expect(w.client.calls, hasLength(2));
      // Only once.
      await round.doubleSeeds();
      expect(w.ads.watched, 1);
    });

    test(
      'doubling: the SSV receipt lands late, so the call is retried',
      () async {
        final w = GamesWorld();
        final c = await w.container();
        final round = GameRound(
          c.read,
          ZadGame.ball,
          retryDelays: const <Duration>[Duration.zero, Duration.zero],
        )..end(10);
        var doubledCalls = 0;
        w.client.answer = (p) {
          if (p['p_doubled'] != true) {
            return <String, Object?>{'granted': 5, 'remaining': 15};
          }
          // Not doubled until the third try: no receipt yet.
          doubledCalls++;
          return <String, Object?>{
            'granted': doubledCalls >= 3 ? 5 : 0,
            'doubled': doubledCalls >= 3,
            'remaining': 10,
          };
        };
        await round.doubleSeeds();
        expect(doubledCalls, 3);
        expect(round.doubled, isTrue);
        expect(round.grant!.granted, 10);
      },
    );

    test('doubling: no receipt at all stops after the retries', () async {
      final w = GamesWorld();
      final c = await w.container();
      final round = GameRound(
        c.read,
        ZadGame.ball,
        retryDelays: const <Duration>[Duration.zero, Duration.zero],
      )..end(10);
      w.client.answer = (p) => <String, Object?>{
        'granted': p['p_doubled'] == true ? 0 : 5,
        'doubled': false,
        'remaining': 15,
      };
      await round.doubleSeeds();
      // The round's report + the first try + 2 retries.
      expect(w.client.calls, hasLength(4));
      expect(round.doubled, isFalse);
      expect(round.busy, isFalse);
    });

    test('an ad closed early or missing says so', () async {
      final w = GamesWorld(ads: FakeRewarded(RewardedOutcome.dismissed));
      final c = await w.container();
      final round = GameRound(c.read, ZadGame.ball)..end(10);
      await round.doubleSeeds();
      expect(round.adDismissed, isTrue);
      expect(round.adUnavailable, isFalse);

      w.ads.outcome = RewardedOutcome.unavailable;
      await round.doubleSeeds();
      expect(round.adUnavailable, isTrue);
      expect(round.adDismissed, isFalse);
    });

    test('the ad is loaded ahead when the round ends', () async {
      final w = GamesWorld();
      final c = await w.container();
      GameRound(c.read, ZadGame.ball).end(10);
      expect(w.ads.preloads, greaterThan(0));
    });

    test('a seeds-only round (tasbiha) reports and doubles', () async {
      final w = GamesWorld();
      final c = await w.container();
      final round = GameRound.seedsOnly(c.read, 'tasbih_garden')..end(33);
      w.client.answer = (p) => <String, Object?>{
        'granted': 1,
        'doubled': p['p_doubled'] == true,
        'remaining': 5,
      };
      await round.claim();
      await round.doubleSeeds();
      expect(w.client.calls.map((e) => e['p_game']).toSet(), <String>{
        'tasbih_garden',
      });
      expect(round.doubled, isTrue);
      expect(round.grant!.granted, 2);
    });

    test('doubling is not offered when the round paid nothing', () async {
      final w = GamesWorld();
      w.client.answer = (_) => <String, Object?>{'granted': 0, 'remaining': 20};
      final c = await w.container();
      final round = GameRound(c.read, ZadGame.ball)..end(1);
      await round.doubleSeeds();
      expect(w.ads.watched, 0);
      expect(w.client.calls, hasLength(1));
      expect(round.doubled, isFalse);
    });

    test('doubling offline does nothing', () async {
      final w = GamesWorld();
      w.client.answer = null;
      final c = await w.container();
      final round = GameRound(c.read, ZadGame.ball)..end(10);
      await round.doubleSeeds();
      expect(w.ads.watched, 0);
      expect(round.doubled, isFalse);
      expect(round.grant, isNull);
    });

    test('doubling without the reward changes nothing', () async {
      final w = GamesWorld(ads: FakeRewarded(RewardedOutcome.dismissed));
      final c = await w.container();
      final round = GameRound(c.read, ZadGame.ball)..end(10);
      await round.doubleSeeds();
      expect(round.doubled, isFalse);
      expect(w.client.calls, hasLength(1));
    });

    test('offline: the round still ends, no grant, nothing queued', () async {
      final w = GamesWorld();
      w.client.answer = null;
      final c = await w.container();
      final round = GameRound(c.read, ZadGame.ball)..end(10);
      await round.claim();
      expect(round.grant, isNull);
      expect(round.busy, isFalse);
    });

    test('doubling error clears busy flag cleanly', () async {
      final w = GamesWorld(ads: _ThrowingRewarded());
      final c = await w.container();
      final round = GameRound(c.read, ZadGame.ball)..end(10);
      await round.doubleSeeds();
      expect(round.busy, isFalse);
      expect(round.doubled, isFalse);
    });
  });
}

class _ThrowingRewarded extends FakeRewarded {
  @override
  Future<RewardedOutcome> watch({
    required String userId,
    AdKind? kind,
  }) async {
    throw StateError('ad crash');
  }
}
