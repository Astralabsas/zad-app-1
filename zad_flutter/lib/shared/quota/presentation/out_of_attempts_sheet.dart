/// The one sheet every «out of attempts» refusal opens by itself: a big
/// «شاهد إعلان وكمّل», the plans, and close.
///
/// The ad plays on the customer's tap only (AdMob: a rewarded ad is never
/// auto-played). After the ad the sheet waits until the server says it granted
/// (SSV), then closes with true and the caller sends the same request again,
/// once. A reward that is late is said so, with a button that looks again;
/// nothing repeats on its own.
///
/// It does not open where no ad may be offered (a subscriber, kids mode, a
/// child's account, ads off): those keep what the screen already shows.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/foundation/squircle.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/ads/data/ad_reward_fallback.dart';
import 'package:zad/shared/ads/data/ad_reward_preview.dart';
import 'package:zad/shared/ads/presentation/watch_ad_button.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/quota/application/attempts_balance_provider.dart';
import 'package:zad/shared/quota/domain/ad_kind.dart';

/// How long after the ad the server is asked, wait by wait, whether it has
/// granted; after the last one the reward is called late.
const List<Duration> rewardConfirmDelays = <Duration>[
  Duration(seconds: 2),
  Duration(seconds: 3),
  Duration(seconds: 5),
  Duration(seconds: 8),
  Duration(seconds: 12),
];

/// One sheet at a time.
class _Gate {
  bool open = false;
}

final _gateProvider = Provider<_Gate>((ref) => _Gate());

/// Opens the sheet for a refusal of [kind]. True once the server has granted
/// the ad's reward: send the request again.
Future<bool> offerAdForRefusal(BuildContext context, AdKind kind) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final gate = container.read(_gateProvider);
  if (gate.open) return false;
  gate.open = true;
  // Held so a subscriber is not taken for a free customer while it loads.
  final balance = container.listen(attemptsBalanceProvider, (_, _) {});
  try {
    await container
        .read(attemptsBalanceProvider.future)
        .timeout(const Duration(seconds: 4), onTimeout: () => null);
    if (!container.read(adsAllowedProvider)) return false;
    final AdRewardPreview? preview;
    try {
      preview = await container
          .read(adRewardPreviewRemoteProvider)
          .preview(kind: kind);
    } on Object catch (e) {
      debugPrint('[ads] preview failed: $e');
      return false;
    }
    if (preview == null || preview.reason == 'kids_no_ads') return false;
    if (!context.mounted) return false;
    final granted = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      useRootNavigator: true,
      backgroundColor: ZadColors.surface,
      shape: zadSquircle(ZadRadii.sheet),
      builder: (_) =>
          OutOfAttemptsSheet(kind: kind, adsBefore: preview!.adsToday),
    );
    return granted ?? false;
  } finally {
    balance.close();
    gate.open = false;
  }
}

/// Offers the ad for a refusal on a screen, and runs [retry] once if the
/// reward arrived and the screen is still there.
Future<void> offerAdThenRetry(
  BuildContext context,
  AdKind kind,
  Future<void> Function() retry,
) async {
  if (await offerAdForRefusal(context, kind) && context.mounted) await retry();
}

enum _Step { offer, confirming, late }

/// The sheet's content.
class OutOfAttemptsSheet extends ConsumerStatefulWidget {
  /// Creates it; [adsBefore] is today's granted ads when it opened.
  const new({required this.kind, required this.adsBefore, super.key});

  /// What ran out.
  final AdKind kind;

  /// The server's count of today's grants before this ad.
  final int adsBefore;

  @override
  ConsumerState<OutOfAttemptsSheet> createState() => _OutOfAttemptsSheetState();
}

class _OutOfAttemptsSheetState extends ConsumerState<OutOfAttemptsSheet> {
  _Step _step = _Step.offer;
  Timer? _next;
  bool _fallbackTried = false;

  @override
  void dispose() {
    _next?.cancel();
    super.dispose();
  }

  void _confirm() {
    setState(() => _step = _Step.confirming);
    _look(0);
  }

  /// Asks, after the wait number [i], whether the server has granted.
  /// After 5 seconds (i >= 1), triggers the safe SSV fallback once if SSV has
  /// not arrived yet.
  void _look(int i) {
    _next?.cancel();
    _next = Timer(rewardConfirmDelays[i], () async {
      AdRewardPreview? now;
      try {
        now = await ref
            .read(adRewardPreviewRemoteProvider)
            .preview(kind: widget.kind);
      } on Object catch (e) {
        debugPrint('[ads] preview failed: $e');
      }
      if (!mounted) return;
      if (now != null && now.adsToday > widget.adsBefore) {
        ref.invalidate(attemptsBalanceProvider);
        Navigator.of(context).pop(true);
        return;
      }
      if (i >= 1 && !_fallbackTried) {
        _fallbackTried = true;
        final granted = await ref
            .read(adRewardFallbackRemoteProvider)
            .grantIfDelayed(
              kind: widget.kind,
              expectedAdsToday: widget.adsBefore,
            );
        if (!mounted) return;
        if (granted) {
          ref.invalidate(attemptsBalanceProvider);
          Navigator.of(context).pop(true);
          return;
        }
      }
      if (i + 1 < rewardConfirmDelays.length) {
        _look(i + 1);
      } else {
        setState(() => _step = _Step.late);
      }
    });
  }

  void _plans() {
    final navigator = Navigator.of(context);
    final under = navigator.context;
    navigator.pop(false);
    unawaited(ZadScreens.showPaywallScreen(under));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return SingleChildScrollView(
      key: const ValueKey<String>('out-of-attempts-sheet'),
      padding: const EdgeInsets.all(ZadSpacing.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            l.outOfAttemptsTitle,
            textAlign: TextAlign.center,
            style: ZadType.titleLarge,
          ),
          const SizedBox(height: ZadSpacing.sm),
          Text(
            switch (_step) {
              _Step.offer => l.adSheetBody,
              _Step.confirming => l.adSheetConfirming,
              _Step.late => l.adSheetLate,
            },
            textAlign: TextAlign.center,
            style: ZadType.bodyMedium.copyWith(color: ZadColors.inkMuted),
          ),
          const SizedBox(height: ZadSpacing.lg),
          switch (_step) {
            _Step.offer => WatchAdButton(
              kind: widget.kind,
              label: l.adSheetWatch,
              prominent: true,
              onEarned: _confirm,
            ),
            _Step.confirming => const Center(
              child: CircularProgressIndicator(),
            ),
            _Step.late => FilledButton(
              key: const ValueKey<String>('ad-sheet-check'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              onPressed: _confirm,
              child: Text(l.adSheetCheckAgain),
            ),
          },
          const SizedBox(height: ZadSpacing.md),
          OutlinedButton.icon(
            key: const ValueKey<String>('ad-sheet-subscribe'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              foregroundColor: ZadColors.forestEmerald,
            ),
            onPressed: _plans,
            icon: const Icon(Icons.workspace_premium, size: 20),
            label: Text(l.adOrPremiumSubscribe),
          ),
          TextButton(
            key: const ValueKey<String>('ad-sheet-close'),
            style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l.commonClose),
          ),
        ],
      ),
    );
  }
}
