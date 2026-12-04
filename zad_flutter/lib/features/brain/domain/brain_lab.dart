/// What `brain_lab` (zad-core-intelligence, E27d) answers: the resilience
/// projection and the cheapest basket. Both are the server's computation; this
/// only reads them. An `empty` reason is the server saying there is nothing to
/// compute from yet (no history, no decision, no shopping list).
library;

import 'package:flutter/foundation.dart';

num _n(Object? v) => v is num ? v : 0;

/// One month of the projection.
@immutable
class ResilienceMonth {
  /// Creates a month.
  const new({required this.month, required this.without, required this.withIt});

  /// `2026-12`.
  final String month;

  /// The balance if nothing is decided.
  final int without;

  /// The balance with the decision.
  final int withIt;
}

/// "لو دفعت كذا، البيت يصمد؟"
@immutable
class ResilienceResult {
  /// Creates a result.
  const new({
    required this.currency,
    required this.months,
    required this.verdict,
    required this.confidenceLow,
    required this.surplusNow,
    required this.surplusAfter,
    this.empty,
    this.firstNegativeMonth,
    this.lowestMonth,
    this.lowestBalance,
    this.paybackMonths,
    this.dailyCutNeeded,
    this.thisMonthVerdict,
  });

  /// Reads the answer.
  factory fromJson(Map<String, dynamic> j) {
    final first = j['first_negative'];
    final low = j['lowest'];
    final month = j['this_month'];
    return ResilienceResult(
      empty: j['empty'] as String?,
      currency: (j['currency'] as String?) ?? '',
      months: <ResilienceMonth>[
        for (final m in (j['months'] as List<dynamic>?) ?? <dynamic>[])
          if (m is Map)
            ResilienceMonth(
              month: '${m['month']}',
              without: _n(m['without']).toInt(),
              withIt: _n(m['with']).toInt(),
            ),
      ],
      verdict: (j['verdict'] as String?) ?? '',
      confidenceLow: j['confidence'] == 'low',
      surplusNow: _n(j['monthly_surplus_now']).toInt(),
      surplusAfter: _n(j['monthly_surplus_after']).toInt(),
      firstNegativeMonth: first is Map ? '${first['month']}' : null,
      lowestMonth: low is Map ? '${low['month']}' : null,
      lowestBalance: low is Map ? _n(low['balance']).toInt() : null,
      paybackMonths: (j['payback_months'] as num?)?.toInt(),
      dailyCutNeeded: (j['daily_cut_needed'] as num?)?.toInt(),
      thisMonthVerdict: month is Map ? month['verdict'] as String? : null,
    );
  }

  /// Why there is no projection, when there is none.
  final String? empty;

  /// The account's currency.
  final String currency;

  /// Month by month.
  final List<ResilienceMonth> months;

  /// `affordable`, `tight` or `not_affordable`.
  final String verdict;

  /// Less than two months of history.
  final bool confidenceLow;

  /// What is left each month now.
  final int surplusNow;

  /// What is left each month after the decision.
  final int surplusAfter;

  /// The first month the balance goes under zero.
  final String? firstNegativeMonth;

  /// The month the balance is lowest.
  final String? lowestMonth;

  /// And how low.
  final int? lowestBalance;

  /// Months the surplus needs to win a one-time cost back.
  final int? paybackMonths;

  /// What to cut each day to break even.
  final int? dailyCutNeeded;

  /// `fits`, `noticeable`, `heavy` or `over` for this cycle.
  final String? thisMonthVerdict;
}

/// One line of the basket.
@immutable
class BasketLine {
  /// Creates a line.
  const new({
    required this.item,
    required this.store,
    required this.qty,
    required this.unitPrice,
    required this.cost,
  });

  /// The item.
  final String item;

  /// Where to buy it.
  final String store;

  /// How many.
  final int qty;

  /// Per unit.
  final double unitPrice;

  /// Line total.
  final double cost;
}

/// "أرخص سلة من قايمتي".
@immutable
class BasketResult {
  /// Creates a result.
  const new({
    required this.currency,
    required this.lines,
    required this.unavailable,
    required this.total,
    required this.fees,
    required this.thinData,
    this.empty,
  });

  /// Reads the answer.
  factory fromJson(Map<String, dynamic> j) => BasketResult(
    empty: j['empty'] as String?,
    currency: (j['currency'] as String?) ?? '',
    lines: <BasketLine>[
      for (final l in (j['lines'] as List<dynamic>?) ?? <dynamic>[])
        if (l is Map)
          BasketLine(
            item: '${l['item']}',
            store: '${l['store']}',
            qty: _n(l['qty']).toInt(),
            unitPrice: _n(l['unit_price']).toDouble(),
            cost: _n(l['cost']).toDouble(),
          ),
    ],
    unavailable: <String>[
      for (final u in (j['unavailable'] as List<dynamic>?) ?? <dynamic>[]) '$u',
    ],
    total: _n(j['total']).toDouble(),
    fees: _n(j['fees']).toDouble(),
    thinData: j['fallback_reason'] == 'thin_price_data',
  );

  /// Why there is no basket, when there is none.
  final String? empty;

  /// The account's currency.
  final String currency;

  /// What to buy where.
  final List<BasketLine> lines;

  /// Items no store has a trusted price for.
  final List<String> unavailable;

  /// The basket's total.
  final double total;

  /// Delivery fees inside the total.
  final double fees;

  /// Too few stores had a price to compare fairly.
  final bool thinData;

  /// The stores in the order they first appear.
  List<String> get stores => <String>{for (final l in lines) l.store}.toList();
}
