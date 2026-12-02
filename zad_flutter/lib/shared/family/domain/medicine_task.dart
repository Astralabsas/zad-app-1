/// The medicine refill task the server opens for one responsible person
/// (`family_chores.source_kind = 'medicine_refill'`): what to buy, how long
/// the pack lasts, how many to record, and the nearest pharmacies the server
/// already found. Every figure is the server's; the phone only reads them.
library;

import 'package:flutter/foundation.dart';

/// One pharmacy the server named, with its distance.
@immutable
class MedicinePharmacy {
  /// Creates a pharmacy.
  const new({required this.name, required this.meters});

  /// Reads one element of `source_meta.pharmacies`; null for a malformed one.
  static MedicinePharmacy? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final name = (raw['name'] as String?)?.trim() ?? '';
    final meters = (raw['meters'] as num?)?.toInt();
    if (name.isEmpty || meters == null || meters < 0) return null;
    return MedicinePharmacy(name: name, meters: meters);
  }

  /// The pharmacy's name.
  final String name;

  /// How far it is from the responsible person's last place, in metres.
  final int meters;
}

/// The task's own facts.
@immutable
class MedicineTask {
  /// Creates a task.
  const new({
    required this.itemId,
    required this.itemName,
    required this.person,
    required this.daysLeft,
    required this.suggestedQty,
    required this.pharmacies,
  });

  /// Reads `source_meta`; null when it is not a medicine task's.
  static MedicineTask? tryParse(String? sourceKind, Object? meta) {
    if (sourceKind != 'medicine_refill' || meta is! Map) return null;
    final itemId = meta['item_id'] as String?;
    final name = (meta['item_name'] as String?)?.trim() ?? '';
    if (itemId == null || name.isEmpty) return null;
    final places = meta['pharmacies'];
    return MedicineTask(
      itemId: itemId,
      itemName: name,
      person: ((meta['person'] as String?) ?? '').trim(),
      daysLeft: (meta['days_left'] as num?)?.toInt() ?? 0,
      suggestedQty: (meta['suggested_qty'] as num?)?.toInt() ?? 30,
      pharmacies: <MedicinePharmacy>[
        if (places is List)
          for (final p in places) ?MedicinePharmacy.tryParse(p),
      ],
    );
  }

  /// The `zad_pharmacy_items` row.
  final String itemId;

  /// The medicine's name.
  final String itemName;

  /// Who it is for (the person's name or the free «لمين؟» text); may be empty.
  final String person;

  /// Whole days the stock still covers (0: not enough for today's doses).
  final int daysLeft;

  /// The quantity the server suggests recording (a month of doses).
  final int suggestedQty;

  /// The nearest pharmacies, nearest first; empty when no place was known.
  final List<MedicinePharmacy> pharmacies;
}
