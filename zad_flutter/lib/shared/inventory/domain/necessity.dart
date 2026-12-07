/// How much the house needs a thing: essential, important or a luxury.
///
/// Pure: the server's essential set (`restock_cycles.dart`) is passed in.
library;

import 'package:zad/shared/inventory/domain/consumption_rate.dart';
import 'package:zad/shared/inventory/domain/inventory_item.dart';
import 'package:zad/shared/inventory/domain/product_family.dart';
import 'package:zad/shared/inventory/domain/receipt_intake.dart';

/// The levels, highest first: [Enum.index] is the rank.
enum Necessity {
  /// Must not run out.
  essential,

  /// Everything else.
  important,

  /// Bought now and then.
  luxury,
}

/// A pantry row's level. The customer's «staple» wins, then an occasional
/// item is a luxury, then the server's [essential] keys ([rateKey]).
Necessity necessityOf(InventoryItem item, Set<String> essential) {
  if (item.restockMode == restockStaple) return Necessity.essential;
  if (item.isOccasional) return Necessity.luxury;
  return necessityOfName(item.itemName, essential);
}

/// The level of a bare name, with no pantry row behind it.
Necessity necessityOfName(String name, Set<String> essential) =>
    essential.contains(rateKey(name))
    ? Necessity.essential
    : Necessity.important;

/// The highest of [levels], which must not be empty.
Necessity highestNecessity(Iterable<Necessity> levels) =>
    levels.reduce((a, b) => a.index <= b.index ? a : b);

/// A shopping line's level: its pantry row's when it matches one (the same
/// name first, else a looser match), else the name's own.
Necessity necessityOfLine(
  String name,
  List<InventoryItem> pantry,
  Set<String> essential,
) {
  var rows = <InventoryItem>[
    for (final item in pantry)
      if (sameItemName(item.itemName, name) ||
          sameProductFamily(item.itemName, name))
        item,
  ];
  if (rows.isEmpty) {
    rows = <InventoryItem>[
      for (final item in pantry)
        if (itemNamesMatch(item.itemName, name)) item,
    ];
  }
  return rows.isEmpty
      ? necessityOfName(name, essential)
      : highestNecessity(rows.map((r) => necessityOf(r, essential)));
}
