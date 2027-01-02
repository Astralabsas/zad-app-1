/// The top of the budget world's body: the money in hand (with the pencil
/// that edits the balance), income against spending against the budget, and
/// the one-line read of the month that opens a chat with Zad.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:zad/core/design/components/zad_pressable.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/core/money/money.dart';
import 'package:zad/features/budget/domain/category_budgets.dart';
import 'package:zad/shared/budget/application/budget_controller.dart';
import 'package:zad/shared/navigation/shell_navigation.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/worlds/art/art.dart';
import 'package:zad/shared/worlds/world_card.dart';

/// A figure as the budget prints it.
String budgetMoney(double v) => NumberFormat('#,##0.##', 'en').format(v);

/// معاك: the pencil, "≈" when unconfirmed, and what is held for coming bills
/// under it. A bill leaves the big figure only once it is paid.
class BudgetAvailableCard extends StatelessWidget {
  /// Creates the card.
  const new({required this.view, required this.currency, super.key});

  /// The budget.
  final BudgetView view;

  /// The currency symbol.
  final String currency;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final balance = view.balance;
    final snapshot = view.snapshot;
    final unsure = view.isStale || view.pendingSpend > 0;
    return ZadWorldCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              ZadArt.icon(ZadIconArt.coin, size: 24),
              const SizedBox(width: ZadSpacing.sm),
              Expanded(
                child: Text(
                  l.financesAvailable,
                  style: ZadType.labelLarge.copyWith(color: ZadColors.inkMuted),
                ),
              ),
              IconButton(
                onPressed: () => ZadScreens.showMonthlyLimitSheet(context),
                tooltip: l.financesEditBalance,
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                icon: Icon(ZadIcons.edit, size: 20, color: ZadColors.inkMuted),
              ),
            ],
          ),
          if (balance == null)
            Text(
              // No answer yet is not «no budget».
              snapshot != null
                  ? l.financesNoBudget
                  : view.isRefreshing
                  ? l.homeGlanceLoading
                  : l.homeGlanceUnknown,
              style: ZadType.titleMedium.copyWith(color: ZadColors.ink),
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: <Widget>[
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '${unsure ? '≈ ' : ''}${budgetMoney(balance)}',
                      // «≈» stays on the left of the figure: in the Arabic
                      // paragraph it jumped to the far side of the number.
                      textDirection: TextDirection.ltr,
                      style: ZadType.figure(34).copyWith(
                        color: balance < 0
                            ? ZadColors.terracottaRust
                            : ZadColors.ink,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: ZadSpacing.sm),
                // The currency is Arabic text; the figures face has no
                // Arabic glyphs.
                Text(
                  currency,
                  style: ZadType.titleMedium.copyWith(
                    color: ZadColors.inkMuted,
                  ),
                ),
              ],
            ),
          if (snapshot != null &&
              snapshot.committed > 0 &&
              view.spendable != null) ...<Widget>[
            const SizedBox(height: ZadSpacing.xs),
            Text(
              l.financesRemainingCommitted(
                '${formatMoney(view.spendable!, currency)} $currency'.trim(),
                '${formatMoney(snapshot.committed, currency)} $currency'.trim(),
              ),
              style: ZadType.labelMedium.copyWith(color: ZadColors.inkMuted),
            ),
          ],
          if (balance != null)
            TextButton.icon(
              key: const ValueKey<String>('why-changed'),
              onPressed: () => ZadScreens.openWhyChanged(context),
              style: TextButton.styleFrom(
                minimumSize: const Size(0, 44),
                padding: EdgeInsets.zero,
              ),
              icon: const Icon(Icons.help_outline_rounded, size: 18),
              label: Text(l.brWhyTitle),
            ),
        ],
      ),
    );
  }
}

/// الدخل · المصروفات · الميزانية, side by side, over how much of the budget
/// the spending has used.
class BudgetSummaryCard extends StatelessWidget {
  /// Creates the card.
  const new({
    required this.income,
    required this.spent,
    required this.budget,
    required this.currency,
    super.key,
  });

  /// Received this cycle.
  final double income;

  /// Spent this cycle.
  final double spent;

  /// The monthly limit.
  final double budget;

  /// Shown after money.
  final String currency;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final used = budget > 0 ? (spent / budget).clamp(0.0, 1.0) : 0.0;
    return ZadWorldCard(
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              _Item(l.txFilterIncome, income, currency, ZadIconArt.coin),
              _Item(l.txFilterExpenses, spent, currency, ZadIconArt.cart),
              _Item(
                l.sectionBudget,
                budget > 0 ? budget : null,
                currency,
                ZadIconArt.jar,
              ),
            ],
          ),
          if (budget > 0) ...<Widget>[
            const SizedBox(height: ZadSpacing.md),
            ClipRRect(
              borderRadius: BorderRadius.circular(ZadRadii.pill),
              child: LinearProgressIndicator(
                value: used,
                minHeight: 10,
                color: spent > budget
                    ? ZadColors.terracottaRust
                    : ZadWorldColors.budget,
                backgroundColor: ZadColors.outlineVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Item extends StatelessWidget {
  const new(this.label, this.amount, this.currency, this.art);

  final String label;

  /// Null when nobody set it: a dash, not a zero.
  final double? amount;
  final String currency;
  final ZadIconArt art;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(
      children: <Widget>[
        ZadArt.icon(art, size: 28),
        const SizedBox(height: ZadSpacing.xs),
        FittedBox(
          child: Text(
            amount == null
                ? '—'
                : '${formatMoney(amount!, currency)} $currency'.trim(),
            style: ZadType.titleMedium.copyWith(fontWeight: FontWeight.w800),
          ),
        ),
        Text(label, style: ZadType.labelSmall.copyWith(color: ZadColors.slate)),
      ],
    ),
  );
}

/// How much of the budget is gone, and a tap to talk it over with زاد.
class BudgetInsightCard extends ConsumerWidget {
  /// Creates the card.
  const new({required this.spent, required this.budget, super.key});

  /// Spent this cycle.
  final double spent;

  /// The monthly limit.
  final double budget;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final insight = budgetInsight(
      spent: spent,
      budget: budget,
      l10n: context.l10n,
    );
    final color = switch (insight.tier) {
      3 => ZadColors.terracottaRust,
      2 => ZadColors.mustardOchre,
      _ => ZadColors.forestEmerald,
    };
    return ZadPressable(
      onPressed: () {
        ref.read(shellNavigationProvider.notifier).open(ShellTab.chat);
        Navigator.of(context).popUntil((r) => r.isFirst);
      },
      semanticLabel: insight.message,
      child: ZadWorldCard(
        child: Row(
          children: <Widget>[
            ZadArt.icon(
              insight.tier >= 2 ? ZadIconArt.bell : ZadIconArt.brain,
              size: 28,
            ),
            const SizedBox(width: ZadSpacing.md),
            Expanded(
              child: Text(
                insight.message,
                style: ZadType.bodyMedium.copyWith(
                  color: color,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Icon(ZadIcons.forward, size: 20, color: color),
          ],
        ),
      ),
    );
  }
}
