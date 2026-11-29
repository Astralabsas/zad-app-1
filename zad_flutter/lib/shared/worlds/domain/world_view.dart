/// What a `zad_view_*` RPC answered, read defensively.
///
/// The server cooks every number and every flag; this only reads the JSON the
/// way it arrives. Anything missing, mistyped or hidden reads as null, and an
/// `ok: false` answer reads as no view at all.
library;

import 'package:zad/core/generated/zad_views.g.dart'
    show ViewAction, ZadViewAction;

/// How loud a row is.
enum WorldLevel {
  /// Gone.
  out,

  /// Running low.
  low,

  /// Fine.
  ok;

  /// Reads the wire value; unknown reads as [ok].
  static WorldLevel parse(Object? v) => switch (v) {
    'out' => out,
    'low' => low,
    _ => ok,
  };
}

/// One row of a world's alert list.
class WorldViewRow {
  /// Creates a row.
  const new({
    required this.id,
    required this.name,
    this.daysLeft,
    this.level = WorldLevel.ok,
    this.promise48h = false,
    this.isPrivate = false,
  });

  /// Reads one entry of `items` / `promise_48h`, or null when it is no map or
  /// has no name.
  static WorldViewRow? tryParse(Object? j) {
    if (j is! Map) return null;
    final name = j['name'];
    if (name is! String || name.trim().isEmpty) return null;
    return WorldViewRow(
      id: '${j['id'] ?? ''}',
      name: name.trim(),
      daysLeft: (j['days_left'] as num?)?.toDouble(),
      level: WorldLevel.parse(j['level']),
      promise48h: j['promise_48h'] == true,
      isPrivate: j['is_private'] == true,
    );
  }

  /// The row's id.
  final String id;

  /// The name.
  final String name;

  /// Days of stock or supply left, when the server knows.
  final double? daysLeft;

  /// How loud.
  final WorldLevel level;

  /// Whether it runs out inside 48 hours.
  final bool promise48h;

  /// Whether it is the member's private medicine.
  final bool isPrivate;
}

/// The next dose, as the pharmacy view gives it.
class WorldNextDose {
  /// Creates one.
  const new({required this.name, this.at});

  /// The medicine.
  final String name;

  /// When.
  final DateTime? at;
}

/// A pantry, pharmacy or member view.
class WorldView {
  /// Creates a view.
  const new({
    this.numbers = const <String, double?>{},
    this.promise48h = const <WorldViewRow>[],
    this.items = const <WorldViewRow>[],
    this.sections = const <String>[],
    this.actions = const <ViewAction>[],
    this.nextDose,
    this.member,
  });

  /// Reads an answer. Null when it is no map or `ok` is not true — the caller
  /// then shows nothing.
  static WorldView? tryParse(Object? json) {
    if (json is! Map || json['ok'] != true) return null;
    final nums = <String, double?>{};
    if (json['numbers'] is Map) {
      (json['numbers'] as Map).forEach((k, v) {
        if (k is String) {
          nums[k] = v is Map ? (v['value'] as num?)?.toDouble() : null;
        }
      });
    }
    List<WorldViewRow> rows(Object? v) => <WorldViewRow>[
      if (v is List)
        for (final e in v) ?WorldViewRow.tryParse(e),
    ];
    final nd = json['next_dose'];
    final m = json['member'];
    return WorldView(
      numbers: nums,
      promise48h: rows(json['promise_48h']),
      items: rows(json['items']),
      sections: <String>[
        if (json['sections'] is List)
          for (final s in json['sections'] as List)
            if (s is String) s,
      ],
      actions: <ViewAction>[
        if (json['available_actions'] is List)
          for (final a in json['available_actions'] as List)
            if (a is Map)
              ViewAction(
                id: ZadViewAction.parse(a['id'] as String?),
                label: (a['label'] as String?) ?? '',
              ),
      ],
      nextDose: nd is Map && nd['name'] is String
          ? WorldNextDose(
              name: nd['name'] as String,
              at: DateTime.tryParse('${nd['at']}'),
            )
          : null,
      member: m is Map ? Map<String, dynamic>.from(m) : null,
    );
  }

  /// `numbers`, key to value; a hidden or missing value is null.
  final Map<String, double?> numbers;

  /// What runs out inside 48 hours.
  final List<WorldViewRow> promise48h;

  /// The listed items.
  final List<WorldViewRow> items;

  /// The sections the server says exist.
  final List<String> sections;

  /// The actions the server offers; [ViewAction.id] is null for one this
  /// build does not know.
  final List<ViewAction> actions;

  /// The next dose, pharmacy only.
  final WorldNextDose? nextDose;

  /// The raw `member` map of a member view.
  final Map<String, dynamic>? member;

  /// One number, or null.
  double? n(String key) => numbers[key];
}
