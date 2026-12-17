/// One finished round of any game: records it locally (best, challenge,
/// streak), reports it to the server for seeds, and offers «ضاعف البذور».
/// Plain class, not a widget: a game's screen owns one per round.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:zad/core/data/providers.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/ads/data/rewarded_ads.dart';
import 'package:zad/shared/auth/application/session_controller.dart';
import 'package:zad/shared/companion/application/game_stats_controller.dart';
import 'package:zad/shared/companion/data/game_reward_remote.dart';
import 'package:zad/shared/companion/domain/zad_game.dart';

/// Reads a provider: `ref.read` of a widget's or a container's ref.
typedef ProviderReader = T Function<T>(ProviderListenable<T> provider);

/// When the doubling call is tried again after the ad: the server doubles
/// only against an SSV receipt from the last 10 minutes (`zad_game_reward`),
/// and the receipt can land a few seconds after the ad closes.
const List<Duration> doubleRetryDelays = <Duration>[
  Duration(seconds: 3),
  Duration(seconds: 8),
];

/// A round's end.
class GameRound extends ChangeNotifier {
  /// For a round of [game]. [retryDelays] is for tests.
  new(this._ref, ZadGame this.game, {this.retryDelays = doubleRetryDelays})
    : id = game.id,
      rewardId = game.rewardId {
    preload();
  }

  /// For a round of a game that is not one of [ZadGame] (the tasbiha garden):
  /// it reports and doubles seeds, and keeps no local best or challenge.
  new seedsOnly(this._ref, this.id, {this.retryDelays = doubleRetryDelays})
    : game = null,
      rewardId = id;

  final ProviderReader _ref;

  /// How long to wait before each further try of the doubling call.
  final List<Duration> retryDelays;

  /// The game; null for a seeds-only round.
  final ZadGame? game;

  /// The id the server knows the game by (`zad_game_reward.p_game`).
  final String id;

  /// The key the server knows the game by (`ZadGame.rewardId`).
  final String rewardId;

  /// The score reported.
  int score = 0;

  /// What the server gave for the round; null offline or before the call.
  GameGrant? grant;

  /// The reward call is in flight.
  bool busy = false;

  /// The doubling went through.
  bool doubled = false;

  /// The ad for doubling did not play.
  bool adUnavailable = false;

  /// The ad was closed before the reward.
  bool adDismissed = false;

  /// The round was recorded.
  bool get ended => _ended;
  bool _ended = false;
  bool _claimed = false;
  bool _disposed = false;

  /// Loads the rewarded ad ahead, so «ضاعف البذور» shows it at once. Not
  /// where ads are not allowed (kids, a plan without ads).
  void preload() {
    try {
      if (_ref(adsAllowedProvider)) {
        unawaited(_ref(rewardedAdsProvider).preload());
      }
    } on Object {
      // A round built as its screen goes away has no ref left to ask with.
    }
  }

  /// Best and challenge, locally, right at the hit. A round that goes on
  /// after «كمّل» records again with its higher score.
  void end(int finalScore) {
    score = finalScore;
    _ended = true;
    final g = game;
    if (g != null) _ref(gameStatsProvider(g.id).notifier).record(finalScore);
    // The end card is about to offer the ad.
    preload();
  }

  /// Reports the round to the server, once.
  Future<void> claim() async {
    if (_claimed || !_ended) return;
    _claimed = true;
    busy = true;
    notifyListeners();
    GameGrant? g;
    try {
      g = await _ref(
        gameRewardRepositoryProvider,
      ).report(rewardId, score).timeout(kScreenReadTimeout);
    } on Object catch (e) {
      debugPrint('[games] no reward repository: $e');
    } finally {
      if (!_disposed) {
        grant = g;
        busy = false;
        notifyListeners();
      }
    }
  }

  /// «ضاعف البذور»: a rewarded ad, then the call again with `doubled`.
  Future<void> doubleSeeds() async {
    final user = _ref(sessionControllerProvider);
    if (doubled || busy || user == null) return;
    await claim();
    final base = grant;
    // Nothing granted for the round (offline, capped, zero): nothing to double.
    if (_disposed || base == null || base.granted <= 0) return;
    busy = true;
    adUnavailable = false;
    adDismissed = false;
    notifyListeners();
    try {
      final outcome = await _ref(rewardedAdsProvider).watch(userId: user);
      if (_disposed) return;
      if (outcome != RewardedOutcome.earned) {
        adUnavailable = outcome == RewardedOutcome.unavailable;
        adDismissed = outcome == RewardedOutcome.dismissed;
        return;
      }
      GameGrant? g;
      // The ad has just closed; its SSV receipt may not be at the server yet,
      // and then the call answers «not doubled». Ask again while it says so.
      for (var i = 0; i <= retryDelays.length; i++) {
        if (i > 0) await Future<void>.delayed(retryDelays[i - 1]);
        if (_disposed) return;
        try {
          g = await _ref(gameRewardRepositoryProvider)
              .report(rewardId, score, doubled: true)
              .timeout(kScreenReadTimeout);
        } on Object catch (e) {
          debugPrint('[games] no reward repository: $e');
        }
        if (g != null && g.doubled) break;
      }
      if (_disposed) return;
      if (g != null) {
        doubled = g.doubled;
        grant = GameGrant(
          granted: base.granted + g.granted,
          remaining: g.remaining,
          doubled: g.doubled,
        );
      }
    } on Object catch (e) {
      debugPrint('[games] double seeds failed: $e');
    } finally {
      if (!_disposed) {
        busy = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
