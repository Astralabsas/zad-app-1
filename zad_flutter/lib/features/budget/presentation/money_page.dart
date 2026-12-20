/// «الفلوس» in the four-tab layout: a plain title, one card (what is
/// available today, the one bar spent / reserved / left), two actions, the
/// latest movements, then one calm «المزيد» list for the rest. The budget's
/// own page (categories, reports, savings challenge) is a line of that list.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat, NumberFormat;
import 'package:timezone/timezone.dart' as tz;
import 'package:zad/core/design/components/zad_card.dart';
import 'package:zad/core/design/components/zad_empty_state.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/budget/application/budget_controller.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/transactions/application/transactions_controller.dart';
import 'package:zad/shared/transactions/presentation/transaction_row.dart';
import 'package:zad/shared/worlds/application/world_views.dart';
import 'package:zad/shared/worlds/world_more_list.dart';
import 'package:zad/shared/worlds/zad_world.dart';

/// How many movements the page shows; the rest is «المعاملات» in the list.
const int kMoneyRecent = 5;

/// The page.
class MoneyPage extends ConsumerWidget {
  /// Creates the page.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final txns = ref.watch(transactionsControllerProvider);
    final zone = tz.getLocation(ref.watch(accountTimeZoneProvider));
    final recent =
        (txns.rows.toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt)))
            .take(kMoneyRecent);
    return ListView(
      key: const PageStorageKey<String>('money'),
      padding: const EdgeInsets.fromLTRB(
        ZadSpacing.gutter,
        ZadSpacing.md,
        ZadSpacing.gutter,
        ZadSpacing.xl,
      ),
      children: <Widget>[
        Text(l.moneyTitle, style: ZadType.worldTitle),
        const SizedBox(height: ZadSpacing.md),
        const _Hero(),
        const SizedBox(height: ZadSpacing.md),
        Row(
          spacing: ZadSpacing.sm,
          children: <Widget>[
            Expanded(
              child: FilledButton(
                key: const ValueKey<String>('money-expense'),
                onPressed: () =>
                    unawaited(ZadScreens.showQuickExpenseSheet(context)),
                style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                child: Text(l.moneyLogExpense, textAlign: TextAlign.center),
              ),
            ),
            Expanded(
              child: OutlinedButton(
                key: const ValueKey<String>('money-receipt'),
                onPressed: () => unawaited(ZadScreens.openZadCamera(context)),
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                child: Text(l.txScanReceipt, textAlign: TextAlign.center),
              ),
            ),
          ],
        ),
        const SizedBox(height: ZadSpacing.lg),
        Text(
          l.moneyRecent,
          style: ZadType.labelLarge.copyWith(color: ZadColors.inkMuted),
        ),
        const SizedBox(height: ZadSpacing.sm),
        if (recent.isNotEmpty)
          ZadCard(
            key: const ValueKey<String>('money-recent'),
            padding: EdgeInsets.zero,
            child: Column(
              children: <Widget>[
                for (final (i, t) in recent.indexed) ...<Widget>[
                  if (i > 0) const Divider(height: 1),
                  TransactionRow(
                    key: ValueKey<String>(t.id),
                    txn: t,
                    time: DateFormat('HH:mm')
                        .format(tz.TZDateTime.from(t.createdAt.toUtc(), zone)),
                  ),
                ],
              ],
            ),
          )
        else if (txns.isRefreshing)
          const Center(child: CircularProgressIndicator())
        else if (txns.error != null)
          ZadEmptyState(
            icon: ZadIcons.budget,
            title: l.commonRetry,
            message: l.budgetNoTransactionsHint,
            action: TextButton(
              onPressed: () => unawaited(
                ref
                    .read(transactionsControllerProvider.notifier)
                    .refresh(force: true),
              ),
              style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
              child: Text(l.commonRetry),
            ),
          )
        else
          ZadEmptyState(
            icon: ZadIcons.budget,
            title: l.budgetNoTransactions,
            message: l.budgetNoTransactionsHint,
          ),
        const SizedBox(height: ZadSpacing.lg),
        ZadMoreList(
          rows: <ZadMoreRow>[
            ?ZadMoreRow.world(ZadWorld.budget, l),
            ?ZadMoreRow.world(ZadWorld.subs, l),
            ZadMoreRow(
              label: l.moneyDebts,
              icon: const Icon(Icons.handshake_outlined),
              open: (c) => ZadScreens.showFinancesScreen(c, initialTab: 2),
            ),
            ?ZadMoreRow.world(ZadWorld.stmt, l),
            ?ZadMoreRow.world(ZadWorld.tx, l),
          ],
        ),
      ],
    );
  }
}

class _Hero extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final budget = ref.watch(budgetControllerProvider);
    final snapshot = budget.snapshot;
    // The server's figure (zad_view_money); the local one only while it is
    // unavailable, as in the budget page.
    final server = ref.watch(moneyViewProvider).value;
    final available = server?.available?.value ?? budget.spendable;
    final perDay =
        server?.dailyAllowanceLeft?.value ??
        (available == null || snapshot == null
            ? 0.0
            : available / math.max(1, snapshot.daysLeft));
    final currency = snapshot?.currency ?? '';
    final unsure = budget.isStale || budget.pendingSpend > 0;
    final fmt = NumberFormat('#,##0', 'en');
    final headline = perDay > 0 ? perDay : available;
    final spent = budget.spent;
    final reserved = snapshot?.committed ?? 0;
    final left = math.max<double>(0, available ?? 0);
    return ZadCard(
      key: const ValueKey<String>('money-hero'),
      radius: ZadRadii.cardLarge,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            perDay > 0 ? l.moneyAvailableToday : l.financesAvailable,
            style: ZadType.labelMedium.copyWith(color: ZadColors.inkMuted),
          ),
          if (headline == null) ...<Widget>[
            const SizedBox(height: ZadSpacing.xs),
            if (budget.isRefreshing)
              const LinearProgressIndicator()
            else ...<Widget>[
              Text(l.financesNoBudget, style: ZadType.titleMedium),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                  onPressed: () =>
                      unawaited(ZadScreens.showMonthlyLimitSheet(context)),
                  style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
                  child: Text(l.financesEditBalance),
                ),
              ),
            ],
          ] else ...<Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: <Widget>[
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '${unsure ? '≈ ' : ''}${fmt.format(headline)}',
                      textDirection: TextDirection.ltr,
                      style: ZadType.figure(40).copyWith(
                        color: headline < 0
                            ? ZadColors.terracottaRust
                            : ZadColors.ink,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: ZadSpacing.sm),
                Text(
                  currency,
                  style: ZadType.titleMedium.copyWith(
                    color: ZadColors.inkMuted,
                  ),
                ),
              ],
            ),
            const SizedBox(height: ZadSpacing.md),
            _Bar(
              parts: <(double, Color)>[
                (spent, ZadColors.terracottaRust),
                (reserved, ZadColors.mustardOchre),
                (left, ZadColors.outlineVariant),
              ],
            ),
            const SizedBox(height: ZadSpacing.sm),
            _Line(
              ZadColors.terracottaRust,
              l.moneyLineSpent,
              fmt.format(spent),
            ),
            _Line(
              ZadColors.mustardOchre,
              l.moneyLineReserved,
              fmt.format(reserved),
            ),
            _Line(ZadColors.outlineVariant, l.moneyLineLeft, fmt.format(left)),
          ],
        ],
      ),
    );
  }
}

/// One bar in three parts; a part of nothing takes no room.
class _Bar extends StatelessWidget {
  const new({required this.parts});

  final List<(double, Color)> parts;

  @override
  Widget build(BuildContext context) {
    final shown = parts.where((p) => p.$1 > 0).toList();
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(ZadRadii.pill),
        child: SizedBox(
          height: 10,
          child: shown.isEmpty
              ? ColoredBox(color: ZadColors.outlineVariant)
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    for (final (v, c) in shown)
                      Expanded(
                        // Whole units: a flex is an int.
                        flex: math.max(1, (v * 100).round()),
                        child: ColoredBox(color: c),
                      ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const new(this.color, this.label, this.value);

  final Color color;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: ZadSpacing.xs),
    child: Row(
      spacing: ZadSpacing.sm,
      children: <Widget>[
        DecoratedBox(
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          child: const SizedBox.square(dimension: 12),
        ),
        Expanded(child: Text(label, style: ZadType.bodyMedium)),
        Text(
          value,
          textDirection: TextDirection.ltr,
          style: ZadType.bodyMedium.copyWith(fontWeight: FontWeight.w800),
        ),
      ],
    ),
  );
}
