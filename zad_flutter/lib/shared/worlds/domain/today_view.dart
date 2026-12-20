/// One ranked card from `zad_view_today()`.
library;

/// The kinds the page draws; the server may send others, which are skipped.
const Set<String> kRankedKinds = <String>{
  'expiring',
  'affiliate',
  'shortage',
  'budget',
};

/// A card: what it is, and the one line saying why it is here.
class TodayCard {
  /// Creates a card.
  const new({required this.kind, required this.why});

  /// «expiring», «affiliate», …
  final String kind;

  /// The «ليه» line.
  final String why;
}

/// Reads the answer; empty on `ok: false` or anything unexpected.
List<TodayCard> parseTodayView(Object? raw) {
  if (raw is! Map || raw['ok'] == false || raw['cards'] is! List) {
    return const <TodayCard>[];
  }
  return <TodayCard>[
    for (final c in raw['cards'] as List<Object?>)
      if (c is Map && c['kind'] is String)
        TodayCard(kind: c['kind'] as String, why: '${c['why'] ?? ''}'),
  ];
}

/// The cards the page draws, in order, one per kind.
List<TodayCard> rankedKinds(List<TodayCard> cards) {
  final seen = <String>{};
  return <TodayCard>[
    for (final c in cards)
      if (kRankedKinds.contains(c.kind) && seen.add(c.kind)) c,
  ];
}
