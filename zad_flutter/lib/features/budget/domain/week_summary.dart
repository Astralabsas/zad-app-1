/// Kotlin's `WeekSummaryMath`: this week's spending against the week before.
/// A share never carries an amount: only the change and the top category.
library;

import 'package:zad/shared/transactions/domain/transaction.dart';

/// The change in percent (null with no week before) and the top category.
typedef WeekSummary = ({int? changePct, String? topCategory});

/// Null when nothing was spent this week. Rows in a currency other than
/// [currency] are left out, as they are from the budget.
WeekSummary? summarizeWeek(
  Iterable<ZadTransaction> rows,
  DateTime now, {
  String? currency,
}) {
  final weekAgo = now.subtract(const Duration(days: 7));
  final twoWeeksAgo = now.subtract(const Duration(days: 14));
  var spent = 0.0;
  var before = 0.0;
  final byCategory = <String, double>{};
  for (final t in rows) {
    if (t.kind != TxnKind.expense || !t.countsTowardBudget) continue;
    if (currency != null && t.currency != null && t.currency != currency) {
      continue;
    }
    final at = t.createdAt;
    if (at.isBefore(twoWeeksAgo) || !at.isBefore(now)) continue;
    final amount = t.amount.abs();
    if (at.isBefore(weekAgo)) {
      before += amount;
      continue;
    }
    spent += amount;
    final c = t.category?.trim() ?? '';
    if (c.isNotEmpty) byCategory[c] = (byCategory[c] ?? 0) + amount;
  }
  if (spent.round() <= 0) return null;
  String? top;
  for (final e in byCategory.entries) {
    if (top == null || e.value > byCategory[top]!) top = e.key;
  }
  return (
    changePct: before.round() > 0
        ? ((spent - before) / before * 100).round()
        : null,
    topCategory: top,
  );
}
