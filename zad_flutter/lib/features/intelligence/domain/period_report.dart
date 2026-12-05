/// The numbers of «تقرير عن مدة» (item 54): what was spent over the last
/// [PeriodReport.days] days, for the whole account or for one person it was
/// spent for. Pure, from the rows already on the phone; nothing is estimated.
library;

import 'package:zad/features/intelligence/domain/spending_series.dart';
import 'package:zad/shared/transactions/domain/transaction.dart';

/// Under this many readings the report says so and draws no conclusions.
const int kPeriodReportMinReadings = 5;

/// One period's report.
class PeriodReport {
  const new _({
    required this.days,
    required this.from,
    required this.to,
    required this.person,
    required this.count,
    required this.total,
    required this.previousTotal,
    required this.categories,
    required this.daily,
  });

  /// Reads [rows] over the [days] civil days ending on [today]. With
  /// [person], only what was tagged as spent for them.
  factory of(
    Iterable<ZadTransaction> rows, {
    required DateTime today,
    required DateTime Function(DateTime utc) local,
    required int days,
    String? person,
  }) {
    final from = DateTime.utc(today.year, today.month, today.day - days + 1);
    final previousFrom = DateTime.utc(from.year, from.month, from.day - days);
    final current = <ZadTransaction>[];
    var previous = 0.0;
    for (final t in rows) {
      if (!t.isExpense || t.kind == TxnKind.transfer || t.amount <= 0) continue;
      if (person != null && t.forPerson != person) continue;
      final l = local(t.createdAt);
      final day = DateTime.utc(l.year, l.month, l.day);
      if (day.isAfter(today)) continue;
      if (!day.isBefore(from)) {
        current.add(t);
      } else if (!day.isBefore(previousFrom)) {
        previous += t.amount;
      }
    }
    return PeriodReport._(
      days: days,
      from: from,
      to: today,
      person: person,
      count: current.length,
      total: current.fold<double>(0, (sum, t) => sum + t.amount),
      previousTotal: previous,
      categories: categoryShares(current),
      daily: dailySpend(current, today: today, local: local, days: days),
    );
  }

  /// The period's length.
  final int days;

  /// First civil day.
  final DateTime from;

  /// Last civil day.
  final DateTime to;

  /// Who it is about; null for everything.
  final String? person;

  /// Readings in the period.
  final int count;

  /// Spent in the period.
  final double total;

  /// Spent in the period of the same length just before.
  final double previousTotal;

  /// Category totals, most first.
  final List<(String, double)> categories;

  /// Spending per day, oldest first.
  final List<(DateTime, double)> daily;

  /// Whether there is enough to show shares and a comparison.
  bool get enough => count >= kPeriodReportMinReadings;

  /// A category's share of [total], in whole percent.
  int share(double amount) => total > 0 ? (amount / total * 100).round() : 0;

  /// Change against the previous period in whole percent; null when there is
  /// nothing to compare with.
  int? get changePct => previousTotal > 0
      ? ((total - previousTotal) / previousTotal * 100).round()
      : null;
}

/// The people anything was spent for, in the order first met.
List<String> reportPeople(Iterable<ZadTransaction> rows) => <String>{
  for (final t in rows)
    if (t.isExpense && (t.forPerson?.isNotEmpty ?? false)) t.forPerson!,
}.toList();
