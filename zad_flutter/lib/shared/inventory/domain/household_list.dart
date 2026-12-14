/// The household's open shopping list: every member's lines as one list.
library;

import 'package:zad/shared/inventory/domain/receipt_intake.dart';
import 'package:zad/shared/inventory/domain/shopping_item.dart';

/// The open list as the household sees it.
class HouseholdList {
  /// Creates a list.
  const new({
    required this.lines,
    required this.twins,
    required this.canWait,
    required this.total,
  });

  /// One line per name, the first one kept.
  final List<ShoppingItem> lines;

  /// A kept line's id to every id with its name (itself included): one tick
  /// covers the same thing two members put on the list.
  final Map<String, List<String>> twins;

  /// Lines that can wait so the rest fits the budget. Never a high one.
  final Set<String> canWait;

  /// The priced lines' total, or null when no line has a price.
  final double? total;
}

/// Folds [open] lines by normalised name. When the priced total is over
/// [spendable], marks the lowest-priority priced lines (dearest first) until
/// the rest fits.
HouseholdList householdList(Iterable<ShoppingItem> open, {double? spendable}) {
  final byName = <String, ShoppingItem>{};
  final twins = <String, List<String>>{};
  for (final line in open) {
    final key = normalizeItemName(line.itemName);
    final kept = byName[key];
    if (kept == null) {
      byName[key] = line;
      twins[line.id] = <String>[line.id];
    } else {
      twins[kept.id]!.add(line.id);
    }
  }
  final lines = byName.values.toList();
  double cost(ShoppingItem i) => i.estimatedPrice * i.quantity;
  final priced = lines.where((i) => i.estimatedPrice > 0).toList();
  final total = priced.isEmpty
      ? null
      : priced.fold<double>(0, (a, i) => a + cost(i));
  final wait = <String>{};
  if (total != null && spendable != null && total > spendable) {
    final order =
        priced.where((i) => i.priority != ShoppingPriority.high).toList()
          ..sort((a, b) {
            final p = a.priority.index.compareTo(b.priority.index);
            return p != 0 ? p : cost(b).compareTo(cost(a));
          });
    var rest = total;
    for (final i in order) {
      if (rest <= spendable) break;
      wait.add(i.id);
      rest -= cost(i);
    }
  }
  return HouseholdList(lines: lines, twins: twins, canWait: wait, total: total);
}
