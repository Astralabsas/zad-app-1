/// What `stock_signals` (zad-core-intelligence, E15) answers: the stock status,
/// medicine by dose, the day's trends, audience restock, price rises, bills
/// against last year, and the suggestions the attention budget let through.
/// Every figure is the server's and carries its own `source`; this only reads
/// them. Nothing is computed here.
library;

import 'package:flutter/foundation.dart';

String _s(Object? v) => v is String ? v : '';
int? _i(Object? v) => v is num ? v.toInt() : null;

List<T> _list<T>(Object? v, T? Function(Map<String, dynamic>) read) => <T>[
  if (v is List)
    for (final e in v)
      if (e is Map) ?read(Map<String, dynamic>.from(e)),
];

/// A pantry item the server judged short.
@immutable
class StockItem {
  /// Creates an item.
  const new({
    required this.name,
    required this.out,
    required this.essential,
    required this.source,
  });

  /// The item's name, as the household wrote it.
  final String name;

  /// Empty (otherwise "about to run out").
  final bool out;

  /// Needed (the household's own call, or bought often), not an impulse buy.
  final bool essential;

  /// What the verdict was computed from.
  final String source;
}

/// A medicine the server judged short, by dose and duration.
@immutable
class MedicineItem {
  /// Creates a medicine.
  const new({
    required this.name,
    required this.status,
    required this.daysLeft,
    required this.source,
  });

  /// The medicine.
  final String name;

  /// `out`, `soon`, `reorder` or `as_needed` (no dose schedule, no forecast).
  final String status;

  /// Whole days the stock covers, when there is a schedule.
  final int? daysLeft;

  /// The arithmetic.
  final String source;
}

/// A day's surge across households.
@immutable
class TrendItem {
  /// Creates a trend.
  const new({required this.item, required this.count, required this.source});

  /// The item.
  final String item;

  /// Purchases today.
  final int count;

  /// What the count is measured against.
  final String source;
}

/// Where a short item is probably in stock.
@immutable
class AudienceItem {
  /// Creates one.
  const new({
    required this.item,
    required this.store,
    required this.probPct,
    required this.source,
  });

  /// The item.
  final String item;

  /// The store.
  final String store;

  /// Probability it is in stock, percent.
  final int probPct;

  /// Where the number comes from.
  final String source;
}

/// A price that rose.
@immutable
class PriceRise {
  /// Creates one.
  const new({
    required this.item,
    required this.pct,
    required this.recent,
    required this.before,
    required this.recentN,
    required this.beforeN,
  });

  /// The item.
  final String item;

  /// Rise, percent.
  final int pct;

  /// Median over the last 14 days.
  final double recent;

  /// Median over the 15 to 60 days before.
  final double before;

  /// Observations behind [recent].
  final int recentN;

  /// Observations behind [before].
  final int beforeN;
}

/// A utility bill against the same month last year.
@immutable
class BillItem {
  /// Creates one.
  const new({
    required this.label,
    required this.month,
    required this.amount,
    this.lastYear,
    this.pctVsLastYear,
  });

  /// The utility.
  final String label;

  /// `2026-12`.
  final String month;

  /// This month's bill.
  final int amount;

  /// The same month a year ago, when there is one.
  final int? lastYear;

  /// The change against it.
  final int? pctVsLastYear;
}

/// A suggestion the budget let through.
@immutable
class StockSuggestion {
  /// Creates one.
  const new({
    required this.name,
    required this.reason,
    required this.essential,
    this.source,
  });

  /// The item or medicine.
  final String name;

  /// `out`, `soon`, `medicine_out` or `medicine_soon`.
  final String reason;

  /// Needed rather than impulse.
  final bool essential;

  /// Why, when it comes from a household staple.
  final String? source;
}

/// The whole answer.
@immutable
class StockSignals {
  /// Creates one.
  const new({
    this.currency = '',
    this.stock = const <StockItem>[],
    this.medicine = const <MedicineItem>[],
    this.trends = const <TrendItem>[],
    this.audience = const <AudienceItem>[],
    this.priceRises = const <PriceRise>[],
    this.bills = const <BillItem>[],
    this.suggestions = const <StockSuggestion>[],
    this.suggestionsDeferred = 0,
    this.suggestionBudget = 0,
    this.unavailable = const <String>[],
  });

  /// Reads the answer.
  factory fromJson(Map<String, dynamic> j) => StockSignals(
    currency: _s(j['currency']),
    stock: _list(
      j['stock'],
      (m) => _s(m['name']).isEmpty
          ? null
          : StockItem(
              name: _s(m['name']),
              out: m['status'] == 'out',
              essential: m['necessity'] == 'essential',
              source: _s(m['source']),
            ),
    ),
    medicine: _list(
      j['medicine'],
      (m) => _s(m['name']).isEmpty
          ? null
          : MedicineItem(
              name: _s(m['name']),
              status: _s(m['status']),
              daysLeft: _i(m['days_left']),
              source: _s(m['source']),
            ),
    ),
    trends: _list(
      j['trends'],
      (m) => _s(m['item']).isEmpty
          ? null
          : TrendItem(
              item: _s(m['item']),
              count: _i(m['count']) ?? 0,
              source: _s(m['source']),
            ),
    ),
    audience: _list(
      j['audience'],
      (m) => _s(m['item']).isEmpty || _i(m['prob_pct']) == null
          ? null
          : AudienceItem(
              item: _s(m['item']),
              store: _s(m['store']),
              probPct: _i(m['prob_pct'])!,
              source: _s(m['source']),
            ),
    ),
    priceRises: _list(
      j['price_rises'],
      (m) => _s(m['item']).isEmpty || _i(m['pct']) == null
          ? null
          : PriceRise(
              item: _s(m['item']),
              pct: _i(m['pct'])!,
              recent: (m['recent'] as num?)?.toDouble() ?? 0,
              before: (m['before'] as num?)?.toDouble() ?? 0,
              recentN: _i(m['recent_n']) ?? 0,
              beforeN: _i(m['before_n']) ?? 0,
            ),
    ),
    bills: _list(
      j['bills'],
      (m) => _s(m['label']).isEmpty || _i(m['amount']) == null
          ? null
          : BillItem(
              label: _s(m['label']),
              month: _s(m['month']),
              amount: _i(m['amount'])!,
              lastYear: _i(m['last_year']),
              pctVsLastYear: _i(m['pct_vs_last_year']),
            ),
    ),
    suggestions: _list(
      j['suggestions'],
      (m) => _s(m['name']).isEmpty
          ? null
          : StockSuggestion(
              name: _s(m['name']),
              reason: _s(m['reason']),
              essential: m['essential'] == true,
              source: m['source'] is String ? m['source'] as String : null,
            ),
    ),
    suggestionsDeferred: _i(j['suggestions_deferred']) ?? 0,
    suggestionBudget: _i(j['suggestion_budget']) ?? 0,
    unavailable: <String>[
      if (j['unavailable'] is List)
        for (final u in j['unavailable'] as List)
          if (u is String) u,
    ],
  );

  /// The account's currency.
  final String currency;

  /// Short pantry items.
  final List<StockItem> stock;

  /// Short medicines.
  final List<MedicineItem> medicine;

  /// Today's surges.
  final List<TrendItem> trends;

  /// Where short items are likely in stock.
  final List<AudienceItem> audience;

  /// Risen prices.
  final List<PriceRise> priceRises;

  /// Bills against last year.
  final List<BillItem> bills;

  /// The suggestions shown today.
  final List<StockSuggestion> suggestions;

  /// How many more the attention budget held back.
  final int suggestionsDeferred;

  /// The daily budget, in suggestions.
  final int suggestionBudget;

  /// Channels that failed to read (not the same as empty).
  final List<String> unavailable;

  /// Whether [channel] could not be read.
  bool failed(String channel) => unavailable.contains(channel);
}

/// What adding a suggestion to the list answered.
@immutable
class SuggestionAdded {
  /// Creates one.
  const new({required this.already, this.actionId});

  /// Reads `zad_stock_suggestion_add`; null when it refused.
  static SuggestionAdded? tryParse(Object? j) {
    if (j is! Map || j['ok'] != true) return null;
    final id = j['action_id'];
    return SuggestionAdded(
      already: j['already'] == true,
      actionId: id is String ? id : null,
    );
  }

  /// It was on the list already; nothing was written and there is nothing to
  /// take back.
  final bool already;

  /// The `agent_actions` row `zad_agent_undo` takes.
  final String? actionId;
}
