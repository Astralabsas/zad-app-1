/// One rewarded ad, shown on the customer's tap (AdMob account opened
/// 2026-10-13).
///
/// The phone never grants anything. The ad carries the customer's id (and
/// what ran out) as SSV `custom_data`; AdMob calls `admob-ssv` with a signed
/// callback, and that grants through `zad_ad_reward_grant`. So
/// [RewardedAds.watch] only says whether AdMob counted the reward — the
/// balance comes from the server a few seconds later.
///
/// Before the first ad: Google's consent form where the law asks for one
/// (UMP), and a content rating of PG.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:zad/shared/ads/data/ad_failure_report.dart';
import 'package:zad/shared/ads/data/ad_revenue.dart';
import 'package:zad/shared/ads/data/ads_sdk.dart';
import 'package:zad/shared/quota/domain/ad_kind.dart';

/// The rewarded ad unit. Debug and profile builds use Google's test unit:
/// tapping one's own live ads is invalid traffic and AdMob suspends accounts
/// for it.
const String rewardedAdUnit = kReleaseMode
    ? 'ca-app-pub-4433736715872551/5974535887'
    : 'ca-app-pub-3940256099942544/5224354917';

/// The SSV `custom_data`: the customer, and after a colon what ran out
/// (`admob-ssv`). Without [kind] the server grants its ladder.
String rewardCustomData(String userId, AdKind? kind) =>
    kind == null ? userId : '$userId:${kind.name}';

/// How a watch ended.
enum RewardedOutcome {
  /// AdMob counted the reward (and SSV confirmed it when required).
  earned,

  /// Local UI callback fired, but server-side verification (SSV) did not
  /// confirm the grant (missing verifier, negative result, or error).
  unverified,

  /// Closed before the reward.
  dismissed,

  /// No ad: no fill, no network, no consent, or the SDK failed.
  unavailable,
}

/// Confirms with the server that an SSV callback for [userId] (and optional
/// [kind]) actually granted the reward.
typedef SsvVerifier =
    Future<bool> Function({required String userId, AdKind? kind});

/// Enforces server-side verification (SSV) before treating a local rewarded-ad
/// callback as [RewardedOutcome.earned].
///
/// When [ssvRequired] is true, a local UI callback alone is never trusted:
/// [verifySsv] must be present and return `true`, otherwise this returns
/// [RewardedOutcome.unverified].
Future<RewardedOutcome> guardRewardedOutcome({
  required bool localEarned,
  required String userId,
  required bool ssvRequired,
  AdKind? kind,
  SsvVerifier? verifySsv,
}) async {
  if (!localEarned) return RewardedOutcome.dismissed;
  final uid = userId.trim();
  if (uid.isEmpty) return RewardedOutcome.unverified;
  if (!ssvRequired) return RewardedOutcome.earned;
  if (verifySsv == null) return RewardedOutcome.unverified;
  try {
    final confirmed = await verifySsv(userId: uid, kind: kind);
    return confirmed ? RewardedOutcome.earned : RewardedOutcome.unverified;
  } on Object catch (e) {
    debugPrint('[ads] ssv verification failed: $e');
    return RewardedOutcome.unverified;
  }
}

/// Wraps any [RewardedAds] with an SSV guard so a local SDK callback alone
/// never produces [RewardedOutcome.earned] when [ssvRequired] is active.
class SsvGuardedRewardedAds implements RewardedAds {
  /// Creates the guarded adapter.
  const new({
    required RewardedAds inner,
    this.ssvRequired = true,
    this.verifySsv,
  }) : _inner = inner;

  final RewardedAds _inner;

  /// When true, [verifySsv] must confirm every local earned callback.
  final bool ssvRequired;

  /// Server-side SSV confirmation check.
  final SsvVerifier? verifySsv;

  @override
  Future<void> preload() => _inner.preload();

  @override
  Future<RewardedOutcome> watch({
    required String userId,
    AdKind? kind,
  }) async {
    final uid = userId.trim();
    if (uid.isEmpty) return RewardedOutcome.unavailable;
    final local = await _inner.watch(userId: uid, kind: kind);
    if (local != RewardedOutcome.earned) return local;
    return await guardRewardedOutcome(
      localEarned: true,
      userId: uid,
      kind: kind,
      ssvRequired: ssvRequired,
      verifySsv: verifySsv,
    );
  }
}

/// Rewarded ads, behind an interface for tests.
abstract interface class RewardedAds {
  /// Loads one ahead if none is ready, so the tap shows it at once.
  Future<void> preload();

  /// Shows the ready ad (or loads one if none is) for [userId], to pay for
  /// [kind].
  Future<RewardedOutcome> watch({required String userId, AdKind? kind});
}

/// AdMob.
class AdMobRewardedAds implements RewardedAds {
  /// Creates the AdMob adapter.
  ///
  /// When [ssvRequired] is true, [watch] will never return
  /// [RewardedOutcome.earned] from the local UI callback alone unless
  /// [verifySsv] confirms the server-side grant.
  new({this.ssvRequired = false, this.verifySsv});

  /// Whether [watch] requires server-side verification before reporting
  /// [RewardedOutcome.earned].
  final bool ssvRequired;

  /// Server-side SSV confirmation check used when [ssvRequired] is true.
  final SsvVerifier? verifySsv;

  RewardedAd? _ready;
  DateTime? _readyAt;
  Future<RewardedAd?>? _loading;

  /// AdMob's own expiry for a loaded ad is an hour.
  static const Duration _keep = Duration(minutes: 50);

  bool get _fresh =>
      _ready != null &&
      _readyAt != null &&
      DateTime.now().difference(_readyAt!) < _keep;

  @override
  Future<void> preload() async {
    if (_fresh || _loading != null) return;
    if (!await AdsSdk.prepare(askConsent: false)) return;
    await _fetch();
  }

  /// One load at a time; the result is kept for the next tap.
  Future<RewardedAd?> _fetch() {
    final running = _loading;
    if (running != null) return running;
    final next = _load()
        .then((ad) {
          if (ad != null) {
            unawaited(_ready?.dispose());
            _ready = ad;
            _readyAt = DateTime.now();
          }
          return ad;
        })
        .whenComplete(() => _loading = null);
    return _loading = next;
  }

  @override
  Future<RewardedOutcome> watch({required String userId, AdKind? kind}) async {
    final uid = userId.trim();
    if (uid.isEmpty) {
      reportAdFailure(
        format: 'rewarded',
        stage: AdFailureStage.unavailable,
        message: 'missing ssv user id',
      );
      return RewardedOutcome.unavailable;
    }
    if (!await AdsSdk.prepare()) {
      reportAdFailure(
        format: 'rewarded',
        stage: AdFailureStage.unavailable,
        message: 'sdk not ready',
      );
      return RewardedOutcome.unavailable;
    }
    RewardedAd? ad;
    if (_fresh) {
      ad = _ready;
      _ready = null;
    } else {
      ad = await _fetch();
      if (identical(ad, _ready)) _ready = null;
    }
    if (ad == null) {
      reportAdFailure(
        format: 'rewarded',
        stage: AdFailureStage.unavailable,
        message: 'no ad loaded',
      );
      return RewardedOutcome.unavailable;
    }

    final done = Completer<RewardedOutcome>();
    var earned = false;
    ad.fullScreenContentCallback = FullScreenContentCallback<RewardedAd>(
      onAdDismissedFullScreenContent: (a) {
        unawaited(a.dispose());
        unawaited(preload());
        if (!done.isCompleted) {
          done.complete(
            earned ? RewardedOutcome.earned : RewardedOutcome.dismissed,
          );
        }
      },
      onAdFailedToShowFullScreenContent: (a, e) {
        debugPrint('[ads] show failed: $e');
        reportAdFailure(
          format: 'rewarded',
          stage: AdFailureStage.show,
          code: e.code,
          domain: e.domain,
          message: e.message,
        );
        unawaited(a.dispose());
        if (!done.isCompleted) done.complete(RewardedOutcome.unavailable);
      },
    );
    try {
      await ad.setServerSideOptions(
        ServerSideVerificationOptions(customData: rewardCustomData(uid, kind)),
      );
      await ad.show(onUserEarnedReward: (_, _) => earned = true);
    } on Object catch (e) {
      debugPrint('[ads] show threw: $e');
      reportAdFailure(
        format: 'rewarded',
        stage: AdFailureStage.show,
        domain: e.runtimeType.toString(),
        message: '$e',
      );
      unawaited(ad.dispose());
      return RewardedOutcome.unavailable;
    }
    final localOutcome = await done.future;
    if (localOutcome != RewardedOutcome.earned) return localOutcome;
    return await guardRewardedOutcome(
      localEarned: true,
      userId: uid,
      kind: kind,
      ssvRequired: ssvRequired,
      verifySsv: verifySsv,
    );
  }

  Future<RewardedAd?> _load() {
    final loaded = Completer<RewardedAd?>();
    unawaited(
      RewardedAd.load(
        adUnitId: rewardedAdUnit,
        request: const AdRequest(),
        rewardedAdLoadCallback: RewardedAdLoadCallback(
          onAdLoaded: (ad) {
            if (loaded.isCompleted) {
              unawaited(ad.dispose()); // too late, the customer was told
            } else {
              ad.onPaidEvent = AdRevenue.reporter(AdFormat.rewarded);
              loaded.complete(ad);
            }
          },
          onAdFailedToLoad: (e) {
            logAdLoadFailure('rewarded', e);
            if (!loaded.isCompleted) loaded.complete(null);
          },
        ),
      ).catchError((Object e) {
        debugPrint('[ads] load threw: $e');
        reportAdFailure(
          format: 'rewarded',
          stage: AdFailureStage.load,
          domain: e.runtimeType.toString(),
          message: '$e',
        );
        if (!loaded.isCompleted) loaded.complete(null);
      }),
    );
    // Given up on after 15 seconds; one that arrives later is disposed above.
    final giveUp = Timer(const Duration(seconds: 15), () {
      if (!loaded.isCompleted) loaded.complete(null);
    });
    return loaded.future.whenComplete(giveUp.cancel);
  }
}

/// The ads in use.
final rewardedAdsProvider = Provider<RewardedAds>((ref) => AdMobRewardedAds());
