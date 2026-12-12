/// «شاهد إعلان وخد محاولات»: the one entry to a rewarded ad (owner, 3/12) — a
/// card with Zado beside it that says what this ad gives, on Home, wherever
/// attempts run out, and big in the out-of-attempts sheet. The ad plays on the
/// tap only.
///
/// Shown only when [adsAllowedProvider] says ads may show and the server's
/// preview says the next ad would be granted — so a tap never ends in an ad
/// that earns nothing. The reward reaches the balance through the server
/// (SSV), so after an ad the button says it is on its way and reads the
/// balance again rather than adding anything itself.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/components/zad_idle_motion.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/ads/application/interstitials.dart';
import 'package:zad/shared/ads/data/ad_reward_fallback.dart';
import 'package:zad/shared/ads/data/ad_reward_preview.dart';
import 'package:zad/shared/ads/data/rewarded_ads.dart';
import 'package:zad/shared/auth/application/session_controller.dart';
import 'package:zad/shared/orb/application/orb_accessory_controller.dart';
import 'package:zad/shared/orb/presentation/companion_orb.dart';
import 'package:zad/shared/quota/application/attempts_balance_provider.dart';
import 'package:zad/shared/quota/domain/ad_kind.dart';
import 'package:zad/shared/quota/domain/attempts_balance.dart';

/// When the balance is read again after an ad: SSV usually lands within a
/// few seconds, sometimes later.
const List<Duration> rewardRereads = <Duration>[
  Duration(seconds: 3),
  Duration(seconds: 10),
];

/// The card, or nothing.
class WatchAdButton extends ConsumerStatefulWidget {
  /// Creates it.
  const new({
    this.onEarned,
    this.beside,
    this.kind,
    this.label,
    this.prominent = false,
    this.margin = EdgeInsets.zero,
    super.key,
  });

  /// What ran out: one ad then pays for exactly that. Null keeps the ladder.
  final AdKind? kind;

  /// The title while an ad can be watched; «شاهد إعلان وخد محاولات» when null.
  final String? label;

  /// The bigger card of the out-of-attempts sheet.
  final bool prominent;

  /// Room around the card, taken only while it shows.
  final EdgeInsets margin;

  /// A second action drawn under the card, and alone when there is no ad to
  /// offer. See `AdOrPremiumActions`.
  final Widget? beside;

  /// Called when AdMob counted the reward, so the screen can run the request
  /// that was refused again without the customer redoing it
  /// (`retryAfterAd`). The balance itself still arrives through the server.
  final VoidCallback? onEarned;

  @override
  ConsumerState<WatchAdButton> createState() => _WatchAdButtonState();
}

class _WatchAdButtonState extends ConsumerState<WatchAdButton> {
  bool _busy = false;
  String? _note;
  final List<Timer> _timers = <Timer>[];
  Timer? _waitOver;
  Timer? _fallbackTimer;
  bool _preloaded = false;
  bool _rewardHandled = false;

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    _waitOver?.cancel();
    _fallbackTimer?.cancel();
    super.dispose();
  }

  void _later(Duration d, VoidCallback f) => _timers.add(
    Timer(d, () {
      if (mounted) f();
    }),
  );

  void _startSsvFallbackTimer(int adsBefore) {
    if (_fallbackTimer != null || _rewardHandled) return;
    _fallbackTimer = Timer(const Duration(seconds: 5), () async {
      if (!mounted || _rewardHandled) return;
      AdRewardPreview? now;
      try {
        now = await ref
            .read(adRewardPreviewRemoteProvider)
            .preview(kind: widget.kind);
      } on Object catch (e) {
        debugPrint('[ads] preview check failed: $e');
      }
      if (!mounted || _rewardHandled) return;
      if (now != null && now.adsToday > adsBefore) {
        _rewardHandled = true;
        ref.invalidate(attemptsBalanceProvider);
        setState(() => _note = 'تمت إضافة المكافأة لرصيدك!');
        _askAgain();
        return;
      }
      _rewardHandled = true;
      final granted = await ref
          .read(adRewardFallbackRemoteProvider)
          .grantIfDelayed(kind: widget.kind, expectedAdsToday: adsBefore);
      if (!mounted || !granted) return;
      ref.invalidate(attemptsBalanceProvider);
      setState(() => _note = 'تمت إضافة المكافأة لرصيدك!');
      _askAgain();
    });
  }

  Future<void> _watch() async {
    final user = ref.read(sessionControllerProvider);
    if (user == null || _busy) return;
    final kind = widget.kind;
    final adsBefore =
        (kind == null
                ? ref.read(adRewardPreviewProvider)
                : ref.read(adKindPreviewProvider(kind)))
            .value
            ?.adsToday ??
        0;
    _fallbackTimer?.cancel();
    _fallbackTimer = null;
    _rewardHandled = false;
    setState(() {
      _busy = true;
      _note = null;
    });
    final outcome = await watchRewardedAd(
      ref.read(rewardedAdsProvider),
      userId: user,
      kind: kind,
      onUserEarnedReward: () {
        if (mounted) _startSsvFallbackTimer(adsBefore);
      },
    );
    if (!mounted) return;
    if (outcome != RewardedOutcome.unavailable) {
      ref.read(interstitialsProvider).rewardedShown();
    }
    setState(() {
      _busy = false;
      _note = switch (outcome) {
        RewardedOutcome.earned => 'المكافأة في الطريق لرصيدك…',
        RewardedOutcome.dismissed => 'الإعلان اتقفل قبل المكافأة.',
        RewardedOutcome.unavailable => 'مفيش إعلان دلوقتي. جرّب كمان شوية.',
      };
    });
    if (outcome == RewardedOutcome.earned) {
      _startSsvFallbackTimer(adsBefore);
      widget.onEarned?.call();
      for (final d in rewardRereads) {
        _later(d, () => ref.invalidate(attemptsBalanceProvider));
      }
    }
    // The count, the box and the minute between two ads all moved.
    _askAgain();
  }

  void _askAgain() {
    ref
      ..invalidate(adRewardPreviewProvider)
      ..invalidate(adKindPreviewProvider);
  }

  @override
  Widget build(BuildContext context) {
    final alone = widget.beside ?? const SizedBox.shrink();
    if (!ref.watch(adsAllowedProvider)) return alone;
    final kind = widget.kind;
    final preview = ref
        .watch(
          kind == null ? adRewardPreviewProvider : adKindPreviewProvider(kind),
        )
        .value;
    if (preview == null || preview.reason == 'kids_no_ads') {
      return alone;
    }

    // Loaded before the tap, so the ad shows the moment it is pressed; only
    // where it is offered, so a child's or a subscriber's phone asks for none.
    if (!_preloaded) {
      _preloaded = true;
      unawaited(ref.read(rewardedAdsProvider).preload());
    }

    final l = context.l10n;
    final waiting = preview.available && preview.waitSeconds > 0;
    // Asks again once the minute is over; one timer, however often this builds.
    if (waiting && !(_waitOver?.isActive ?? false)) {
      _waitOver = Timer(Duration(seconds: preview.waitSeconds), () {
        if (mounted) _askAgain();
      });
    }

    final String title;
    if (preview.capped) {
      title = 'خلصت إعلانات النهارده';
    } else if (waiting) {
      title = 'الإعلان الجاي بعد دقيقة';
    } else {
      title = widget.label ?? l.adCardTitle;
    }
    final offered = preview.available && !preview.capped;
    final card = _AdCard(
      title: title,
      gives: offered ? l.adCardGives(rewardLabel(l, preview)) : null,
      more: offered ? l.adCardMore : null,
      amount: offered && !waiting ? preview.total + _extras(preview) : 0,
      big: widget.prominent,
      busy: _busy,
      onTap: preview.available && !waiting && !_busy
          ? () => unawaited(_watch())
          : null,
    );

    return Padding(
      padding: widget.margin,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          card,
          if (_note != null) ...<Widget>[
            const SizedBox(height: ZadSpacing.xs),
            Text(
              _note!,
              key: const ValueKey<String>('watch-ad-note'),
              textAlign: TextAlign.center,
              style: ZadType.bodySmall.copyWith(color: ZadColors.ink),
            ),
          ],
          if (widget.beside case final beside?) ...<Widget>[
            const SizedBox(height: ZadSpacing.sm),
            beside,
          ],
        ],
      ),
    );
  }
}

/// The voice questions and images of an ad, for the card's «+n».
int _extras(AdRewardPreview p) => p.rewardVoice + p.rewardImages + p.rewardText;

/// Zado, the words, and the prize.
class _AdCard extends ConsumerWidget {
  const new({
    required this.title,
    required this.gives,
    required this.more,
    required this.amount,
    required this.big,
    required this.busy,
    required this.onTap,
  });

  final String title;
  final String? gives;
  final String? more;
  final int amount;
  final bool big;
  final bool busy;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final size = big ? 64.0 : 46.0;
    final radius = BorderRadius.circular(ZadRadii.card);
    final moving =
        ZadIdleMotion.loops && !MediaQuery.disableAnimationsOf(context);
    final soft = ZadType.bodySmall.copyWith(color: ZadColors.mint100);
    return Opacity(
      opacity: onTap == null && !busy ? .65 : 1,
      child: ZadShine(
        radius: ZadRadii.card,
        child: Material(
          color: Colors.transparent,
          child: Ink(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: AlignmentDirectional.topStart,
                end: AlignmentDirectional.bottomEnd,
                colors: <Color>[ZadColors.green700, ZadColors.emeraldDeep],
              ),
              borderRadius: radius,
            ),
            child: Semantics(
              button: true,
              enabled: onTap != null,
              child: InkWell(
                key: const ValueKey<String>('watch-ad'),
                borderRadius: radius,
                onTap: onTap,
                child: Padding(
                  padding: EdgeInsets.all(big ? ZadSpacing.lg : ZadSpacing.md),
                  child: Row(
                    children: <Widget>[
                      DecoratedBox(
                        decoration: const BoxDecoration(
                          color: ZadColors.mint50,
                          shape: BoxShape.circle,
                        ),
                        child: SizedBox.square(
                          dimension: size,
                          child: _zado(ref, size * .9, moving),
                        ),
                      ),
                      const SizedBox(width: ZadSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              title,
                              style:
                                  (big
                                          ? ZadType.titleMedium
                                          : ZadType.titleSmall)
                                      .copyWith(color: Colors.white),
                            ),
                            if (gives case final line?) Text(line, style: soft),
                            if (more case final line?)
                              Text(
                                line,
                                style: soft.copyWith(
                                  color: ZadColors.mintGlow,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: ZadSpacing.sm),
                      _prize(),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The customer's companion; a play mark where it cannot be drawn (no
  /// device store, as in a bare test host).
  Widget _zado(WidgetRef ref, double size, bool moving) {
    try {
      ref.watch(orbAccessoryProvider);
    } on Object {
      return const Icon(
        Icons.play_circle_fill_rounded,
        color: ZadColors.emeraldDeep,
      );
    }
    return Center(
      child: RepaintBoundary(
        child: CompanionOrb(size: size, animated: moving, lively: moving),
      ),
    );
  }

  /// The reward as a gold pill, so it reads as a prize.
  Widget _prize() {
    if (busy) {
      return const SizedBox.square(
        dimension: 20,
        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
      );
    }
    const gift = ZadIdle(
      kind: ZadIdleKind.wiggle,
      child: Icon(
        Icons.card_giftcard_rounded,
        size: 22,
        color: ZadColors.emeraldDeep,
      ),
    );
    return DecoratedBox(
      key: amount > 0 ? const ValueKey<String>('watch-ad-pill') : null,
      decoration: BoxDecoration(
        color: const Color(0xFFFFC53D),
        borderRadius: BorderRadius.circular(ZadRadii.pill),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: ZadSpacing.sm,
          vertical: ZadSpacing.xs,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            gift,
            if (amount > 0) ...<Widget>[
              const SizedBox(width: ZadSpacing.xs),
              Text(
                '+${plainDigits(amount)}',
                style: ZadType.labelLarge.copyWith(
                  color: ZadColors.emeraldDeep,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// What one ad gives: «٥ رسايل + سؤال صوتي + صورة».
String rewardLabel(ZadL10n l, AdRewardPreview p) {
  final parts = <String>[
    if (p.reward > 0) messagesLabel(l, p.reward),
    if (p.rewardVoice == 1) l.rewardVoiceOne,
    if (p.rewardVoice > 1) l.rewardVoiceMany(plainDigits(p.rewardVoice)),
    if (p.rewardImages == 1) l.rewardImageOne,
    if (p.rewardImages > 1) l.rewardImageMany(plainDigits(p.rewardImages)),
    if (p.rewardText > 0) attemptsLabel(p.rewardText),
  ];
  return parts.isEmpty ? attemptsLabel(p.total) : parts.join(' + ');
}

/// «رسالة»، «رسالتين»، «٥ رسايل»، «١١ رسالة».
String messagesLabel(ZadL10n l, int n) {
  if (n == 1) return l.messagesOne;
  if (n == 2) return l.messagesTwo;
  return n <= 10
      ? l.messagesFew(plainDigits(n))
      : l.messagesMany(plainDigits(n));
}
