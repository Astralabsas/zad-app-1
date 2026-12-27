/// What counts as running out, and why.
///
/// A pure function over the pantry: no clock, no storage, no network. The day
/// is passed in because "is this expiring" is a civil-date question, and
/// reading `DateTime.now()` inside would answer it against the device's own
/// zone — which is the wrong zone for an account whose market is elsewhere,
/// and the wrong answer by a whole day either side of midnight.
library;

import 'package:zad/shared/inventory/domain/consumption_rate.dart';
import 'package:zad/shared/inventory/domain/inventory_item.dart';
import 'package:zad/shared/inventory/domain/necessity.dart';
import 'package:zad/shared/inventory/domain/product_family.dart';
import 'package:zad/shared/inventory/domain/receipt_intake.dart';
import 'package:zad/shared/inventory/domain/shopping_item.dart';

/// Why something needs buying.
enum ShortageReason {
  /// None left at all.
  outOfStock,

  /// Past its date.
  expired,

  /// At or below the threshold.
  runningLow,

  /// Still in date, but not for long.
  expiringSoon,
}

/// One thing that needs buying, and the reason.
class Shortage {
  /// Creates a shortage.
  const new({required this.item, required this.reason, this.essential = false});

  /// The pantry row.
  final InventoryItem item;

  /// Why it is here.
  final ShortageReason reason;

  /// Whether the house must not run out of it ([Necessity.essential]).
  final bool essential;

  /// How the shopping list should rank it.
  ///
  /// Nothing left, or nothing usable left, earns `high`, and so does an
  /// essential item running low. If everything a pantry scan turned up were
  /// urgent, the ranking would say nothing at all.
  ShoppingPriority get priority => switch (reason) {
    ShortageReason.outOfStock ||
    ShortageReason.expired => ShoppingPriority.high,
    ShortageReason.runningLow =>
      essential ? ShoppingPriority.high : ShoppingPriority.medium,
    ShortageReason.expiringSoon => ShoppingPriority.medium,
  };
}

/// Everything in [items] that needs buying, most urgent first.
///
/// Each row appears **once**, under its most urgent reason. A carton that is
/// both the last one and going off tomorrow is one line on the shopping list,
/// not two — the Kotlin screens dedupe the same way (`distinctBy { it.id }`)
/// after unioning the two sets.
List<Shortage> shortagesIn(
  List<InventoryItem> items, {
  required DateTime today,
  int expiringWithinDays = 3,
  Map<String, ConsumptionRate> rates = const <String, ConsumptionRate>{},
  Set<String> notYetDue = const <String>{},
  Set<String> essential = const <String>{},
  // The server's runout days by item id; they decide where they exist.
  Map<String, double> serverDays = const <String, double>{},
}) {
  final shortages = <Shortage>[];
  bool isEssential(InventoryItem i) =>
      necessityOf(i, essential) == Necessity.essential;

  for (final group in groupPantry(items)) {
    if (!group.isFamily) {
      final item = group.members.single;
      final reason = shortageReasonFor(
        item,
        today: today,
        expiringWithinDays: expiringWithinDays,
        rate: rates[rateKey(item.itemName)],
        notYetDue: notYetDue.contains(rateKey(item.itemName)),
        serverDays: serverDays[item.id],
      );
      if (reason != null) {
        shortages.add(
          Shortage(item: item, reason: reason, essential: isEssential(item)),
        );
      }
      continue;
    }
    // A staple under several brands is one stock (product_family.dart): it
    // runs out or runs low once, under the staple's name — eight bottles of
    // water across five brands are not five shortages. A date is still a
    // row's own: an expired bottle is that bottle.
    final familyRate = _sumRates(<String>[
      group.name,
      for (final m in group.members) m.itemName,
    ], rates);
    final familyEssential = group.members.any(isEssential);
    // The staple's days are its stocked rows' together, or none at all.
    final stocked = group.members.where((m) => m.quantity > 0);
    final familyDays =
        stocked.isNotEmpty && stocked.every((m) => serverDays[m.id] != null)
        ? stocked.fold<double>(0, (sum, m) => sum + serverDays[m.id]!)
        : null;
    if (group.isShortOut) {
      shortages.add(
        Shortage(
          item: group.representative,
          reason: ShortageReason.outOfStock,
          essential: familyEssential,
        ),
      );
    } else if (!group.isOccasional &&
        _isLow(
          quantity: group.total,
          threshold: group.threshold,
          rate: familyRate,
          serverDays: familyDays,
          fresh: group.members.any((m) => _addedOn(m, today)),
          // One brand bought recently keeps the staple off the list.
          notYetDue:
              notYetDue.contains(rateKey(group.name)) ||
              group.members.any((m) => notYetDue.contains(rateKey(m.itemName))),
        )) {
      shortages.add(
        Shortage(
          item: group.representative,
          reason: ShortageReason.runningLow,
          essential: familyEssential,
        ),
      );
    }
    for (final item in group.members) {
      final days = item.daysUntilExpiry(today);
      if (item.quantity > 0 && days != null && days < 0) {
        shortages.add(
          Shortage(
            item: item,
            reason: ShortageReason.expired,
            essential: isEssential(item),
          ),
        );
      }
    }
  }

  // Most urgent first, essentials first within a reason, then by name so the
  // order is stable between two runs over the same pantry — a list that
  // reshuffles itself on every rebuild is a list nobody can scan.
  shortages.sort((a, b) {
    final byReason = a.reason.index.compareTo(b.reason.index);
    if (byReason != 0) return byReason;
    if (a.essential != b.essential) return a.essential ? -1 : 1;
    return a.item.itemName.compareTo(b.item.itemName);
  });

  return shortages;
}

/// Why one row needs buying, or null when it does not.
///
/// An occasional item (ZAD_PLAN ٣.١٠ — herring, bought every couple of months)
/// is never out or low: at zero the house simply has none right now. Only its
/// date can still make it worth buying.
ShortageReason? shortageReasonFor(
  InventoryItem item, {
  required DateTime today,
  int expiringWithinDays = 3,
  ConsumptionRate? rate,
  bool notYetDue = false,
  double? serverDays,
}) {
  if (item.quantity <= 0) {
    return item.isOccasional ? null : ShortageReason.outOfStock;
  }

  final days = item.daysUntilExpiry(today);
  // Past its date first: a full jar of something that went off last week is
  // not "running low", and calling it that would put it below an item there
  // are two of.
  if (days != null && days < 0) return ShortageReason.expired;

  if (!item.isOccasional &&
      _isLow(
        quantity: item.quantity,
        threshold: item.effectiveThreshold,
        rate: rate,
        fresh: _addedOn(item, today),
        notYetDue: notYetDue,
        serverDays: serverDays,
      )) {
    return ShortageReason.runningLow;
  }
  if (days != null && days <= expiringWithinDays) {
    return ShortageReason.expiringSoon;
  }
  return null;
}

/// The open shopping lines a pantry restock of [item] has answered.
///
/// «زودت المية ومابتتشطبش»: raising a count in the pantry left the same item
/// on the shopping list, because the pantry only ever added to the list. A
/// line naming [item] is answered once [item] is no longer short; a + that
/// still leaves it short answers nothing — ticking the line off would only
/// put it straight back on the list.
List<ShoppingItem> linesRestockedBy(
  InventoryItem item, {
  required List<Shortage> shortages,
  required List<ShoppingItem> shopping,
}) {
  // Still short — itself, or its staple across every brand.
  if (shortages.any(
    (s) =>
        s.item.id == item.id ||
        sameProductFamily(s.item.itemName, item.itemName),
  )) {
    return const <ShoppingItem>[];
  }
  return <ShoppingItem>[
    for (final line in shopping)
      if (line.isOutstanding &&
          (itemNamesMatch(line.itemName, item.itemName) ||
              sameProductFamily(line.itemName, item.itemName)))
        line,
  ];
}

/// How many days of use count as "running low" once the house's rate is known:
/// what is left lasts this long or less.
const double kLowStockDays = 2;

/// Running low, by the house's own use when it is known (the owner drinks two
/// bottles of water a day: four bottles is two days, low; ten is not), else
/// by the threshold — but never on the day the row was added. The owner's
/// milk went in at 1.5 with the default threshold of 2 and was on the
/// shopping list half a second later (2026-11-03): the customer had just
/// said what the house has, not that it is running out.
///
/// [notYetDue]: the server's nightly verdict from the item's purchase cycle
/// (`restock_cycles.dart`) — the owner's ghee, bought at 1 against a
/// threshold of 2, was back on the list the day after (2026-11-06). Zero is
/// still out of stock either way; a known rate still wins.
bool _isLow({
  required double quantity,
  required double threshold,
  required ConsumptionRate? rate,
  required bool fresh,
  bool notYetDue = false,
  double? serverDays,
}) {
  // The server's days know the time passed and the customer's correction.
  if (serverDays != null) return serverDays <= kLowStockDays;
  if (rate != null && rate.perDay > 0) {
    return quantity / rate.perDay <= kLowStockDays;
  }
  return quantity <= threshold && !fresh && !notYetDue;
}

/// Whether [item] was added on [today] (a civil date in the account's zone).
/// Compared on the UTC date: a day either way only shortens the grace.
bool _addedOn(InventoryItem item, DateTime today) {
  final at = item.createdAt;
  if (at == null) return false;
  final d = at.toUtc();
  return d.year == today.year && d.month == today.month && d.day == today.day;
}

/// One rate for a family: the brands' rates added up, or the staple's own.
ConsumptionRate? _sumRates(
  List<String> names,
  Map<String, ConsumptionRate> rates,
) {
  var perDay = 0.0;
  var known = false;
  final seen = <String>{};
  for (final n in names) {
    final key = rateKey(n);
    if (!seen.add(key)) continue;
    final r = rates[key];
    if (r == null) continue;
    perDay += r.perDay;
    known = known || r.known;
  }
  return perDay > 0 ? (perDay: perDay, known: known) : null;
}
