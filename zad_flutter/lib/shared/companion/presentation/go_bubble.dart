/// «تعالى نروح …»: the bubble beside Zado (see `go_bubble.dart`). A tap opens
/// the screen; the × or a swipe hides it for the day. No animation of its own,
/// so reduced motion needs nothing.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/chat/domain/agent_screen.dart';
import 'package:zad/shared/companion/application/go_bubble.dart';

/// The bubble, or nothing. [onGo] opens the screen it names.
class GoBubble extends ConsumerWidget {
  /// Creates it.
  const new({required this.onGo, super.key});

  /// Opens [AgentScreen].
  final void Function(AgentScreen screen) onGo;

  /// Its width.
  static const double width = 220;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final screen = ref.watch(goBubbleProvider);
    if (screen == null) return const SizedBox.shrink();
    final l = context.l10n;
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
}
