/// Shown above the shutter or pick buttons when a free customer has zero
/// photos left in the current cycle: one short line plus the rewarded-ad /
/// subscribe pair ([AdOrPremiumActions]) for [AdKind.scan].
///
/// The buttons underneath stay enabled — the server decides, never the app.
/// Hides itself when the balance is unknown, a photo is available, or ads may
/// not be shown (subscribers, child accounts, kids mode).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/quota/application/attempts_balance_provider.dart';
import 'package:zad/shared/quota/domain/ad_kind.dart';
import 'package:zad/shared/quota/presentation/ad_or_premium_actions.dart';

/// Proactive ad offer when free photos left is zero.
class EmptyPhotosOffer extends ConsumerWidget {
  /// Creates the offer.
  const new({this.margin = EdgeInsets.zero, super.key});

  /// Outer padding applied only while the offer is shown.
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final balance = ref.watch(attemptsBalanceProvider).value;
    if (balance == null || balance.imagesLeft != 0) {
      return const SizedBox.shrink();
    }
    if (!ref.watch(adsAllowedProvider)) return const SizedBox.shrink();
    return Padding(
      key: const ValueKey<String>('empty-photos-offer'),
      padding: margin,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            context.l10n.scanEmptyPhotosLine,
            textAlign: TextAlign.center,
            style: ZadType.bodySmall.copyWith(color: ZadColors.inkMuted),
          ),
          const SizedBox(height: ZadSpacing.sm),
          const AdOrPremiumActions(kind: AdKind.scan),
        ],
      ),
    );
  }
}
