/// `zad_view_family_stock()` and `zad_view_remote_member(p_subject)`, read
/// defensively. Every number is the server's: what a viewer may see (a minor
/// sees nothing, a child only to a guardian, money only with consent) is
/// decided there, and a value it did not send is not drawn.
library;

/// One almost-finished item.
class StockLowItem {
  /// Creates an item.
  const new({required this.name, required this.quantity});

  /// Reads one entry, or null with no name.
  static StockLowItem? tryParse(Object? j) {
    if (j is! Map) return null;
    final name = ((j['name'] as String?) ?? '').trim();
    if (name.isEmpty) return null;
    return StockLowItem(
      name: name,
      quantity: (j['quantity'] as num?)?.toInt() ?? 0,
    );
  }

  /// The item.
  final String name;

  /// What is left.
  final int quantity;
}

/// One member's share of the household stock.
class StockMemberShare {
  /// Creates a share.
  const new({
    required this.userId,
    required this.isMe,
    required this.items,
    required this.low,
  });

  /// Reads one entry, or null with no account.
  static StockMemberShare? tryParse(Object? j) {
    if (j is! Map) return null;
    final id = j['user_id'];
    if (id is! String || id.isEmpty) return null;
    return StockMemberShare(
      userId: id,
      isMe: j['is_me'] == true,
      items: (j['items'] as num?)?.toInt() ?? 0,
      low: (j['low'] as num?)?.toInt() ?? 0,
    );
  }

  /// The account.
  final String userId;

  /// Whether it is the viewer.
  final bool isMe;

  /// Items this member holds.
  final int items;

  /// Of those, how many are almost finished.
  final int low;
}

/// The household stock summary.
class FamilyStock {
  /// Creates the summary.
  const new({
    required this.items,
    required this.low,
    required this.out,
    required this.expiring,
    required this.lowItems,
    required this.members,
  });

  /// Reads the answer; null on failure, `ok: false` or the wrong view.
  static FamilyStock? tryParse(Object? raw) {
    if (raw is! Map || raw['ok'] != true || raw['view'] != 'family_stock') {
      return null;
    }
    List<T> list<T>(Object? v, T? Function(Object?) f) => <T>[
      if (v is List)
        for (final e in v)
          if (f(e) case final T x) x,
    ];
    return FamilyStock(
      items: (raw['items'] as num?)?.toInt() ?? 0,
      low: (raw['low'] as num?)?.toInt() ?? 0,
      out: (raw['out'] as num?)?.toInt() ?? 0,
      expiring: (raw['expiring_7d'] as num?)?.toInt() ?? 0,
      lowItems: list(raw['low_items'], StockLowItem.tryParse),
      members: list(raw['members'], StockMemberShare.tryParse),
    );
  }

  /// All items.
  final int items;

  /// Almost finished.
  final int low;

  /// Finished.
  final int out;

  /// Expiring within a week.
  final int expiring;

  /// The closest to running out.
  final List<StockLowItem> lowItems;

  /// Who holds what.
  final List<StockMemberShare> members;

  /// The share of [userId], or null.
  StockMemberShare? shareOf(String userId) =>
      members.where((m) => m.userId == userId).firstOrNull;
}

/// One far member as the viewer may see them.
class RemoteMemberView {
  /// Creates the view.
  const new({
    required this.isChild,
    required this.sections,
    required this.locked,
    required this.stockItems,
    required this.stockLow,
    required this.lowItems,
    this.isRemote = false,
    this.pending = const <String>{},
    this.askable = const <String>{},
    this.currency,
    this.medicinesActive,
    this.medicinesLow,
    this.missedDoses,
    this.spent30d,
    this.topSpend = const <RemoteSpendLine>[],
  });

  /// Reads the answer; null on failure, `ok: false` or the wrong view.
  static RemoteMemberView? tryParse(Object? raw) {
    if (raw is! Map || raw['ok'] != true || raw['view'] != 'remote_member') {
      return null;
    }
    final stock = raw['stock'];
    final meds = raw['medicines'];
    final spend = raw['spending'];
    Set<String> set(Object? v) => <String>{
      if (v is List)
        for (final e in v)
          if (e is String) e,
    };
    return RemoteMemberView(
      isChild: raw['kind'] == 'child',
      sections: set(raw['sections']),
      locked: set(raw['locked']),
      isRemote: raw['remote'] == true,
      pending: set(raw['pending']),
      askable: set(raw['askable']),
      currency: (raw['currency'] as String?)?.trim(),
      stockItems: stock is Map ? (stock['items'] as num?)?.toInt() ?? 0 : 0,
      stockLow: stock is Map ? (stock['low'] as num?)?.toInt() ?? 0 : 0,
      lowItems: <StockLowItem>[
        if (stock is Map && stock['low_items'] is List)
          for (final e in stock['low_items'] as List)
            if (StockLowItem.tryParse(e) case final StockLowItem x) x,
      ],
      medicinesActive: meds is Map ? (meds['active'] as num?)?.toInt() : null,
      medicinesLow: meds is Map ? (meds['low'] as num?)?.toInt() : null,
      missedDoses: meds is Map ? (meds['missed_7d'] as num?)?.toInt() : null,
      spent30d: spend is Map ? (spend['spent_30d'] as num?)?.toDouble() : null,
      topSpend: <RemoteSpendLine>[
        if (spend is Map && spend['top'] is List)
          for (final e in spend['top'] as List)
            if (e is Map)
              RemoteSpendLine(
                category: '${e['category'] ?? ''}',
                amount: (e['amount'] as num?)?.toDouble() ?? 0,
              ),
      ],
    );
  }

  /// A child (seen by a guardian only).
  final bool isChild;

  /// The parts the viewer may see: `stock`, `medicines`, `spending`.
  final Set<String> sections;

  /// The parts waiting for the member's consent.
  final Set<String> locked;

  /// The server flagged this member as away (a student abroad, travelling).
  final bool isRemote;

  /// Locked parts this viewer already asked for, waiting for the member.
  final Set<String> pending;

  /// Locked parts this viewer may ask for now (never for a child).
  final Set<String> askable;

  /// The member's own currency, for the spending numbers.
  final String? currency;

  /// Items in the member's stock.
  final int stockItems;

  /// Of those, almost finished.
  final int stockLow;

  /// The closest to running out.
  final List<StockLowItem> lowItems;

  /// Medicines in use; null when not shared.
  final int? medicinesActive;

  /// Medicines nearly finished; null when not shared.
  final int? medicinesLow;

  /// Doses missed this week; null when not shared.
  final int? missedDoses;

  /// Spent in 30 days; null when not shared.
  final double? spent30d;

  /// The three biggest categories.
  final List<RemoteSpendLine> topSpend;
}

/// A spending category and its total.
class RemoteSpendLine {
  /// Creates a line.
  const new({required this.category, required this.amount});

  /// The category.
  final String category;

  /// Its total.
  final double amount;
}
