/// «تعالى نروح …»: the bubble beside Zado (see `go_bubble.dart`). A tap opens
/// the screen; the × or a swipe hides it for the day. No animation of its own,
/// so reduced motion needs nothing.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/bank/application/bank_access_controller.dart';
import 'package:zad/shared/chat/domain/agent_screen.dart';
import 'package:zad/shared/companion/application/go_bubble.dart';

/// The bubble, or nothing. [onGo] opens the screen it names; [onBank] opens
/// the bank-reading enable screen when the channel stopped.
class GoBubble extends ConsumerWidget {
  /// Creates it.
  const new({required this.onGo, this.onBank, super.key});

  /// Opens [AgentScreen].
  final void Function(AgentScreen screen) onGo;

  /// Opens the enable screen; without it the bank bubble does not show.
  final VoidCallback? onBank;

  /// Its width.
  static const double width = 220;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final bank = onBank;
    if (bank != null && ref.watch(bankBubbleProvider)) {
      return _bankBubble(context, ref, l, bank);
    }
    final screen = ref.watch(goBubbleProvider);
    if (screen == null) return const SizedBox.shrink();
    final text = switch (screen) {
      AgentScreen.pharmacy => l.goBubblePharmacy,
      AgentScreen.budget => l.goBubbleBudget,
      AgentScreen.shopping => l.goBubbleShopping,
      AgentScreen.inventory => l.goBubbleInventory,
      AgentScreen.recipes => l.goBubbleRecipes,
      AgentScreen.subscriptions => l.goBubbleSubscriptions,
      AgentScreen.documents => l.goBubbleDocuments,
      _ => l.goBubbleInsights,
    };
    void dismiss() => ref.read(goBubbleProvider.notifier).dismiss();
    return Dismissible(
      key: const ValueKey<String>('go-bubble'),
      onDismissed: (_) => dismiss(),
      child: Material(
        color: Colors.white,
        elevation: 3,
        borderRadius: BorderRadius.circular(ZadRadii.chip),
        child: Row(
          children: <Widget>[
            Expanded(
              child: InkWell(
                key: const ValueKey<String>('go-bubble-open'),
                borderRadius: BorderRadius.circular(ZadRadii.chip),
                onTap: () {
                  dismiss();
                  onGo(screen);
                },
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(
                    start: ZadSpacing.md,
                    top: ZadSpacing.sm,
                    bottom: ZadSpacing.sm,
                  ),
                  child: Text(
                    text,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: ZadType.labelMedium.copyWith(
                      color: ZadColors.ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
            IconButton(
              key: const ValueKey<String>('go-bubble-close'),
              tooltip: l.goBubbleDismiss,
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.close, size: 16),
              onPressed: dismiss,
            ),
          ],
        ),
      ),
    );
  }

  Widget _bankBubble(
    BuildContext context,
    WidgetRef ref,
    ZadL10n l,
    VoidCallback open,
  ) {
    final battery = ref.watch(bankBatteryRestrictedProvider).value ?? false;
    return Material(
      key: const ValueKey<String>('bank-bubble'),
      color: Colors.white,
      elevation: 3,
      borderRadius: BorderRadius.circular(ZadRadii.chip),
      child: Padding(
        padding: const EdgeInsetsDirectional.only(start: ZadSpacing.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    l.goBubbleBank,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: ZadType.labelMedium.copyWith(
                      color: ZadColors.ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  key: const ValueKey<String>('bank-bubble-close'),
                  tooltip: l.goBubbleDismiss,
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.close, size: 16),
                  onPressed: () =>
                      ref.read(bankBubbleDismissedProvider.notifier).dismiss(),
                ),
              ],
            ),
            Wrap(
              children: <Widget>[
                TextButton(
                  key: const ValueKey<String>('bank-bubble-open'),
                  onPressed: open,
                  child: Text(l.goBubbleBankAction),
                ),
                if (battery)
                  TextButton(
                    key: const ValueKey<String>('bank-bubble-battery'),
                    onPressed: () =>
                        unawaited(ref.read(batteryExemptionRequestProvider)()),
                    child: Text(l.goBubbleBattery),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
