/// Kotlin's `ZadCentralBrain.generateReport` and `buildExportText`: the
/// monthly report behind «تصدير التقرير الشهري» — computed on the phone from
/// the rows already here, no model call.
///
/// The numbers follow Kotlin's rules to the letter: spending and income are
/// `txn_kind`-based (an ATM withdrawal is not spending), the server's budget
/// cycle (the calendar month without one), the health score counts money only
/// (inventory was
/// taken out of it on 2026-09-07), and fixed obligations (rent, instalments,
/// bills) never count as "discretionary". The Arabic wording is Kotlin's, in
/// the ARB files.
library;

import 'package:intl/intl.dart' show NumberFormat;
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/intelligence/domain/category_shown.dart';
import 'package:zad/shared/budget/domain/safe_daily_spend.dart';
import 'package:zad/shared/subscriptions/domain/subscription.dart';
import 'package:zad/shared/transactions/domain/daily_spend.dart';
import 'package:zad/shared/transactions/domain/transaction.dart';

/// A category's month.
class CategorySpend {
  /// Creates one.
  const new({
    required this.category,
    required this.spent,
    required this.budget,
  });

  /// The stored category.
  final String category;

  /// Spent this month.
  final double spent;

  /// Its ceiling, 0 when none.
  final double budget;

  /// Percent of the ceiling used.
  int get pctUsed => budget > 0 ? (spent / budget * 100).toInt() : 0;

  /// Over the ceiling.
  bool get isOverBudget => budget > 0 && spent > budget;
}

/// Kotlin's `SpendingPower`.
class SpendingPower {
  /// Creates one.
  const new({
    required this.dailySafeSpend,
    required this.currentDailyAvg,
    required this.daysLeftInMonth,
    required this.powerPct,
    required this.status,
  });

  /// Safe to spend a day; null without a ceiling.
  final double? dailySafeSpend;

  /// Actual daily average.
  final double? currentDailyAvg;

  /// Days left, today included.
  final int daysLeftInMonth;

  /// Remaining as a share of the ceiling; null without one.
  final int? powerPct;

  /// قوي / متوازن / ضعيف / خطر / غير محدد.
  final String status;
}

/// Kotlin's `BehaviorProfile`.
class BehaviorProfile {
  /// Creates one.
  const new({
    required this.topSpendingDay,
    required this.weekendSharePct,
    required this.avgTransaction,
    required this.impulsePurchases,
  });

  /// The weekday spent on most.
  final String topSpendingDay;

  /// Friday + Saturday share.
  final int weekendSharePct;

  /// Average expense.
  final double avgTransaction;

  /// Expenses over twice the average in the last 30 days.
  final int impulsePurchases;
}

/// Kotlin's `MonthComparison`.
class MonthComparison {
  /// Creates one.
  const new({
    required this.thisMonthSpent,
    required this.lastMonthSpent,
    required this.deltaPct,
  });

  /// This month so far.
  final double thisMonthSpent;

  /// Last month up to the same day.
  final double lastMonthSpent;

  /// Positive = spending more.
  final int deltaPct;
}

/// Kotlin's `BrainReport`, the parts the export reads.
class BrainReport {
  /// Creates one.
  const new({
    required this.healthScore,
    required this.healthLabel,
    required this.totalSpent,
    required this.totalIncome,
    required this.budget,
    required this.remaining,
    required this.categoryBreakdown,
    required this.topMerchants,
    required this.subscriptionsMonthlyCost,
    required this.insights,
    required this.spendingPower,
    required this.behaviorProfile,
    required this.monthComparison,
    required this.hasEnoughData,
  });

  /// 0–100.
  final int healthScore;

  /// ممتاز / جيد / يحتاج انتباه / خطر.
  final String healthLabel;

  /// Spent this month.
  final double totalSpent;

  /// Income this month.
  final double totalIncome;

  /// The monthly ceiling.
  final double budget;

  /// Null without a ceiling.
  final double? remaining;

  /// Per category, most spent first.
  final List<CategorySpend> categoryBreakdown;

  /// Top five payees.
  final List<(String, double)> topMerchants;

  /// Every active recurring charge.
  final double subscriptionsMonthlyCost;

  /// Ready notes.
  final List<String> insights;

  /// The safe-spend gauge.
  final SpendingPower spendingPower;

  /// Null under five expenses.
  final BehaviorProfile? behaviorProfile;

  /// Null without a previous month.
  final MonthComparison? monthComparison;

  /// Any transaction this month.
  final bool hasEnoughData;
}

// l10n: data-begin (matched against a subscription's category and title)
const List<String> _fixedKeywords = <String>[
  'إيجار',
  'ايجار',
  'قسط',
  'أقساط',
  'اقساط',
  'rent',
  'installment',
  'mortgage',
  'loan',
];
// l10n: data-end

bool _isFixed(Subscription s) {
  if (s.type == 'bill' || s.type == 'installment' || s.type == 'rent') {
    return true;
  }
  final hay = '${s.category ?? ''} ${s.title}'.toLowerCase();
  return _fixedKeywords.any(hay.contains);
}

/// Kotlin's `financialHealthScore` — money only.
int financialHealthScore({
  required double budget,
  required double totalSpent,
  required int overBudgetCategories,
  required double discretionaryMonthlyCost,
}) {
  var score = 100;
  if (budget > 0) {
    final pct = (totalSpent / budget * 100).toInt();
    score -= pct >= 100
        ? 40
        : pct >= 90
        ? 30
        : pct >= 75
        ? 15
        : 0;
  }
  score -= overBudgetCategories * 8;
  if (budget > 0 && discretionaryMonthlyCost > budget * 0.25) score -= 10;
  return score.clamp(0, 100);
}

/// Builds the report. [local] converts an instant to the account's wall
/// clock; [today] is the account's civil date; [predictDaysLeft] is the
/// consumption learner's forecast for a pantry item. [recentTransactions]
/// and [now] feed [averageDailySpend], whose window outlives the period
/// [transactions] holds. [cycleStart] and
/// [cycleEnd] (the day after the last) are the server's civil dates.
BrainReport buildBrainReport({
  required List<ZadTransaction> transactions,
  required List<ZadTransaction> recentTransactions,
  required DateTime now,
  required List<Subscription> subscriptions,
  required List<String> pantryNames,
  required Map<String, double> categoryBudgets,
  required List<String> standardCategories,
  required double budget,
  // The server's figures, queued spending off — the ones Home shows. Null when
  // it has none: the report then says it does not know.
  required double? balance,
  required double? spendable,
  required int daysLeft,
  required DateTime today,
  required DateTime Function(DateTime) local,
  required int? Function(String) predictDaysLeft,
  required String Function(double) money,
  DateTime? cycleStart,
  DateTime? cycleEnd,
  ZadL10n? l,
}) {
  final s10n = l ?? zadL10nArabic;
  DateTime day(ZadTransaction t) {
    final l = local(t.createdAt);
    return DateTime.utc(l.year, l.month, l.day);
  }

  final monthStart = cycleStart ?? DateTime.utc(today.year, today.month);
  final monthTx = transactions.where(
    (t) =>
        !day(t).isBefore(monthStart) &&
        (cycleStart == null || cycleEnd == null || day(t).isBefore(cycleEnd)),
  );
  final totalSpent = monthTx
      .where((t) => t.kind == TxnKind.expense)
      .fold<double>(0, (s, t) => s + t.amount);
  final totalIncome = monthTx
      .where((t) => t.kind == TxnKind.income)
      .fold<double>(0, (s, t) => s + t.amount);
  final remaining = balance;

  final spentByCategory = <String, double>{};
  for (final t in monthTx.where((t) => t.kind == TxnKind.expense)) {
    final c = t.category ?? 'أخرى'; // l10n: data
    spentByCategory[c] = (spentByCategory[c] ?? 0) + t.amount;
  }
  final breakdown =
      <CategorySpend>[
          for (final c in standardCategories)
            CategorySpend(
              category: c,
              spent: spentByCategory[c] ?? 0,
              budget: categoryBudgets[c] ?? 0,
            ),
        ].where((c) => c.spent > 0 || c.budget > 0).toList()
        ..sort((a, b) => b.spent.compareTo(a.spent));

  final merchants = <String, double>{};
  for (final t in monthTx.where((t) => t.kind == TxnKind.expense)) {
    final k = t.merchantName ?? t.title;
    merchants[k] = (merchants[k] ?? 0) + t.amount;
  }
  final topMerchants =
      (merchants.entries.toList()..sort((a, b) => b.value.compareTo(a.value)))
          .take(5)
          .map((e) => (e.key, e.value))
          .toList();

  final active = subscriptions.where((s) => s.isActive).toList();
  final subsMonthly = active.fold<double>(0, (s, x) => s + x.amount);
  final discretionary = active.where((s) => !_isFixed(s)).toList();
  final discretionaryCost = discretionary.fold<double>(
    0,
    (s, x) => s + x.amount,
  );

  final forecasts = <(String, int)>[
    for (final n in pantryNames)
      if (predictDaysLeft(n) case final d?) (n, d),
  ]..sort((a, b) => a.$2.compareTo(b.$2));

  final score = financialHealthScore(
    budget: budget,
    totalSpent: totalSpent,
    overBudgetCategories: breakdown.where((c) => c.isOverBudget).length,
    discretionaryMonthlyCost: discretionaryCost,
  );
  final label = score >= 85
      ? s10n.irHealthExcellent
      : score >= 65
      ? s10n.irHealthGood
      : score >= 40
      ? s10n.irHealthAttention
      : s10n.irHealthDanger;

  final insights = <String>[];
  if (breakdown.isNotEmpty) {
    final top = breakdown.first;
    insights.add(
      s10n.irInsightTop(categoryShown(top.category, s10n), money(top.spent)),
    );
  }
  for (final c in breakdown.where((c) => c.isOverBudget)) {
    insights.add(
      s10n.irInsightOverBudget(
        categoryShown(c.category, s10n),
        money(c.spent - c.budget),
      ),
    );
  }
  if (discretionaryCost > 0) {
    insights.add(
      s10n.irInsightSubs(
        money(discretionaryCost),
        money(discretionaryCost * 12),
      ),
    );
    if (budget > 0 && discretionaryCost > budget * 0.2) {
      final most = discretionary.reduce((a, b) => a.amount >= b.amount ? a : b);
      insights.add(
        s10n.irInsightSubsShare(
          (discretionaryCost / budget * 100).toInt(),
          most.title,
          money(most.amount),
        ),
      );
    }
    const streaming = <String>[
      'netflix',
      'نتفلكس', // l10n: data
      'شاهد', // l10n: data
      'shahid',
      'osn',
      'prime',
      'disney',
    ];
    final streams = subscriptions
        .where(
          (s) =>
              s.isActive &&
              streaming.any((k) => s.title.toLowerCase().contains(k)),
        )
        .toList();
    if (streams.length >= 2) {
      final cheapest = streams.reduce((a, b) => a.amount <= b.amount ? a : b);
      insights.add(
        s10n.irInsightStreams(streams.length, money(cheapest.amount)),
      );
    }
  }
  for (final (name, days) in forecasts) {
    if (days <= 2) {
      insights.add(s10n.irInsightRunsOut(name, days < 0 ? 0 : days));
      break;
    }
  }
  final avgDaily = averageDailySpend(recentTransactions, now: now);
  if (avgDaily != null && remaining != null && remaining > 0) {
    insights.add(
      s10n.irInsightBalanceLasts(
        money(avgDaily),
        (remaining / avgDaily).toInt(),
      ),
    );
  }

  final dailySafe = spendable == null
      ? null
      : safeDailySpend(
          spendable: spendable,
          daysLeft: daysLeft,
        ).clamp(0, double.infinity).toDouble();
  final powerPct = budget > 0 && remaining != null
      ? (remaining / budget * 100).toInt().clamp(0, 100)
      : null;
  final power = SpendingPower(
    dailySafeSpend: dailySafe,
    currentDailyAvg: avgDaily,
    daysLeftInMonth: daysLeft,
    powerPct: powerPct,
    status: switch (powerPct) {
      null => s10n.irPowerUnknown,
      >= 60 => s10n.irPowerStrong,
      >= 35 => s10n.irPowerBalanced,
      >= 15 => s10n.irPowerWeak,
      _ => s10n.irHealthDanger,
    },
  );

  final expenses = monthTx.where((t) => t.isExpense).toList();
  BehaviorProfile? profile;
  if (expenses.length >= 5) {
    final byDay = <int, double>{};
    var weekend = 0.0;
    for (final t in expenses) {
      final w = local(t.createdAt).weekday;
      byDay[w] = (byDay[w] ?? 0) + t.amount;
      if (w == DateTime.friday || w == DateTime.saturday) weekend += t.amount;
    }
    final total = expenses.fold<double>(0, (s, t) => s + t.amount);
    final avg = total / expenses.length;
    final top = byDay.entries.isEmpty
        ? null
        : byDay.entries.reduce((a, b) => a.value >= b.value ? a : b);
    final since = today.subtract(const Duration(days: 30));
    profile = BehaviorProfile(
      topSpendingDay: top == null
          ? s10n.irDayUnknown
          // DateTime.weekday: Monday 1 … Sunday 7, the select's d1 … d7.
          : s10n.irWeekdayFull('d${top.key}'),
      weekendSharePct: (weekend / (total > 0 ? total : 1) * 100).toInt(),
      avgTransaction: avg,
      impulsePurchases: expenses
          .where((t) => day(t).isAfter(since) && t.amount > avg * 2)
          .length,
    );
  }

  final lastMonthStart = DateTime.utc(
    monthStart.year,
    monthStart.month - 1,
    monthStart.day,
  );
  final lastMonth = transactions
      .where(
        (t) =>
            t.isExpense &&
            !day(t).isBefore(lastMonthStart) &&
            day(t).isBefore(monthStart),
      )
      .toList();
  MonthComparison? comparison;
  if (lastMonth.isNotEmpty) {
    final cutoff = lastMonthStart.add(today.difference(monthStart));
    final sameDay = lastMonth
        .where((t) => !day(t).isAfter(cutoff))
        .fold<double>(0, (s, t) => s + t.amount);
    comparison = MonthComparison(
      thisMonthSpent: totalSpent,
      lastMonthSpent: sameDay,
      deltaPct: sameDay > 0
          ? ((totalSpent - sameDay) / sameDay * 100).toInt()
          : 0,
    );
  }

  if (dailySafe != null &&
      dailySafe > 0 &&
      avgDaily != null &&
      avgDaily > dailySafe) {
    insights.insert(
      0,
      s10n.irInsightDailyHigh(money(avgDaily), money(dailySafe)),
    );
  }
  if (comparison != null) {
    if (comparison.deltaPct <= -10) {
      insights.insert(
        0,
        s10n.irInsightSaved(
          -comparison.deltaPct,
          money(comparison.lastMonthSpent - comparison.thisMonthSpent),
        ),
      );
    } else if (comparison.deltaPct >= 15) {
      insights.insert(0, s10n.irInsightSpentMore(comparison.deltaPct));
    }
  }
  if (profile != null && profile.impulsePurchases >= 3) {
    insights.add(s10n.irInsightImpulse(profile.impulsePurchases));
  }

  return BrainReport(
    healthScore: score,
    healthLabel: label,
    totalSpent: totalSpent,
    totalIncome: totalIncome,
    budget: budget,
    remaining: remaining,
    categoryBreakdown: breakdown,
    topMerchants: topMerchants,
    subscriptionsMonthlyCost: subsMonthly,
    insights: insights,
    spendingPower: power,
    behaviorProfile: profile,
    monthComparison: comparison,
    hasEnoughData: monthTx.isNotEmpty,
  );
}

/// Kotlin's `buildExportText`, line for line.
String buildExportText(
  BrainReport r, {
  required DateTime today,
  required String Function(double) money,
  ZadL10n? l,
}) {
  final s10n = l ?? zadL10nArabic;
  String percent(int v) => s10n.irPercent('$v');
  final number = NumberFormat('#,##0.##', 'en');
  final unknown = s10n.irExportUnknown;
  final safe = r.spendingPower.dailySafeSpend;
  final b = StringBuffer()
    ..writeln(s10n.irExportTitle(today.month, today.year))
    ..writeln('═══════════════════════════')
    ..writeln(s10n.irExportHealth(r.healthScore, r.healthLabel))
    ..writeln(
      s10n.irExportPower(
        r.spendingPower.status,
        safe == null ? unknown : money(safe),
      ),
    )
    ..writeln()
    ..writeln(s10n.irExportNumbers)
    ..writeln(s10n.irExportBudget(money(r.budget)))
    ..writeln(s10n.irExportSpent(money(r.totalSpent)))
    ..writeln(s10n.irExportIncome(money(r.totalIncome)))
    ..writeln(
      s10n.irExportRemaining(
        r.remaining == null ? unknown : money(r.remaining!),
      ),
    );
  if (r.subscriptionsMonthlyCost > 0) {
    b.writeln(s10n.irExportSubs(money(r.subscriptionsMonthlyCost)));
  }
  if (r.monthComparison case final mc?) {
    final sign = mc.deltaPct >= 0 ? '+' : '-';
    b
      ..writeln()
      ..writeln(s10n.irExportCompare)
      ..writeln(
        s10n.irExportThisLast(
          money(mc.thisMonthSpent),
          money(mc.lastMonthSpent),
          '$sign${percent(mc.deltaPct.abs())}',
        ),
      );
  }
  if (r.categoryBreakdown.isNotEmpty) {
    b
      ..writeln()
      ..writeln(s10n.irExportByCategory);
    for (final c in r.categoryBreakdown) {
      b.write('• ${categoryShown(c.category, s10n)}: ${money(c.spent)}');
      if (c.budget > 0) {
        b.write(s10n.irExportOf(number.format(c.budget), percent(c.pctUsed)));
      }
      b.writeln();
    }
  }
  if (r.topMerchants.isNotEmpty) {
    b
      ..writeln()
      ..writeln(s10n.irExportTop);
    for (final (name, amount) in r.topMerchants) {
      b.writeln('• $name: ${money(amount)}');
    }
  }
  if (r.behaviorProfile case final bp?) {
    b
      ..writeln()
      ..writeln(s10n.irExportBehavior)
      ..writeln(s10n.irExportTopDay(bp.topSpendingDay))
      ..writeln(s10n.irExportWeekend(percent(bp.weekendSharePct)))
      ..writeln(s10n.irExportAvg(money(bp.avgTransaction)));
    if (bp.impulsePurchases > 0) {
      b.writeln(s10n.irExportImpulse(bp.impulsePurchases));
    }
  }
  if (r.insights.isNotEmpty) {
    b
      ..writeln()
      ..writeln(s10n.irExportNotes);
    for (final i in r.insights.take(6)) {
      b.writeln('• $i');
    }
  }
  b
    ..writeln()
    ..writeln(s10n.irExportSignature);
  return b.toString();
}
