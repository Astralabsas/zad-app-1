/// The two ways to get more of Zad (owner 1/12): the rewarded-ad card
/// ([WatchAdButton]) with «اشترك بريميوم» under it. Every place an AI
/// request runs out of attempts uses this one widget.
///
/// The ad plays on the customer's tap only; [WatchAdButton] hides itself for
/// subscribers, kids and where ads are off, and the plans then take the full
/// width. Kids mode sells nothing: a child cannot buy.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/components/zad_idle_motion.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/ads/presentation/watch_ad_button.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/quota/application/attempts_balance_provider.dart';
import 'package:zad/shared/quota/domain/ad_kind.dart';

/// The pair.
class AdOrPremiumActions extends ConsumerWidget {
  /// Creates it.
  const new({
    this.onEarned,
    this.watchAd = true,
    this.premiumLabel,
    this.paidLabel,
    this.premiumKey = 'ad-or-premium-subscribe',
    this.onPremium,
    this.kind,
    super.key,
  });

  /// Passed to [WatchAdButton.kind]: what ran out here.
  final AdKind? kind;

  /// Passed to [WatchAdButton.onEarned].
  final VoidCallback? onEarned;

  /// False where an ad cannot buy the request back.
  final bool watchAd;

  /// The free customer's button; «اشترك بريميوم» when null.
  final String? premiumLabel;

  /// A paying customer's button; none when null.
  final String? paidLabel;

  /// The plans button's key.
  final String premiumKey;

  /// Opens the plans; [ZadScreens.showPaywallScreen] when null.
  final VoidCallback? onPremium;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Unknown plan (offline, older server): the free default.
    final free = ref.watch(attemptsBalanceProvider).value?.isFree ?? true;
    final label = free
        ? premiumLabel ?? context.l10n.adOrPremiumSubscribe
        : paidLabel;
    // Where ads may show it is not kids mode ([adsAllowedProvider]).
    final kids =
        label != null &&
        !ref.watch(adsAllowedProvider) &&
        ref.watch(kidsModeActiveProvider);
    final Widget? premium = kids || label == null
        ? null
        : ZadShine(
            child: FilledButton.icon(
              key: ValueKey<String>(premiumKey),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                backgroundColor: ZadColors.forestEmerald,
              ),
              onPressed:
                  onPremium ??
                  () => unawaited(ZadScreens.showPaywallScreen(context)),
              icon: const ZadIdle(
                kind: ZadIdleKind.wiggle,
                stagger: 2,
                child: Icon(Icons.workspace_premium, size: 20),
              ),
              label: Text(label, textAlign: TextAlign.center),
            ),
          );
    if (!watchAd) return premium ?? const SizedBox.shrink();
    return WatchAdButton(onEarned: onEarned, beside: premium, kind: kind);
  }
}
