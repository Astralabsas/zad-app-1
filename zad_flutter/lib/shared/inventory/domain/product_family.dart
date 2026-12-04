/// Product families: the rows that are one stock.
///
/// The owner's pantry held eight bottles of water as five rows — «ماء
/// إيلان», «ماء بونا», «مياه إيلا…», «مياه دا…», «مياه نـ…» — and every one
/// of them read as its own thing: each flagged «منخفض», each put on the
/// shopping list, while the house had plenty of water (2026-09-30).
///
/// What counts as the same product is `product_identity.dart`: water, salt,
/// sugar and eggs are one stock under any brand; rice, cheese, oil and the
/// rest are one stock per variant («رز بسمتي» is not «رز أبيض»). Everything
/// else keeps one row per name.
library;

import 'package:zad/shared/inventory/domain/inventory_item.dart';
import 'package:zad/shared/inventory/domain/product_identity.dart';
import 'package:zad/shared/inventory/domain/receipt_intake.dart';
import 'package:zad/shared/inventory/domain/shopping_item.dart';

/// The stock [name] belongs to («مياه», «جبنة رومي»), or null when it stands
/// alone.
String? productFamilyOf(String name) => identifyProduct(name).label;

/// The kind of thing [name] is, whatever its variant: «مناديل مبللة» →
/// «مناديل».
String? productTypeOf(String name) => identifyProduct(name).type;

/// What tells [name] apart inside its family: «ماء إيلان» → «إيلان». The
/// whole name when nothing is left, or when it is not in a family.
String brandWithinFamily(String name) {
  final id = identifyProduct(name);
  if (id.label == null) return name.trim();
  final words = name.trim().split(RegExp(r'\s+'));
  final rest = <String>[
    for (final w in words)
      if (!isPackagingWord(normalizeItemName(w)) &&
          !namesProduct(normalizeItemName(w), id))
        w,
  ];
  return rest.isEmpty ? name.trim() : rest.join(' ');
}

/// Whether [a] and [b] are the same stock.
bool sameProductFamily(String a, String b) {
  final fa = productFamilyOf(a);
  return fa != null && fa == productFamilyOf(b);
}

/// Rows that count as one stock: a staple's brands, or a single row.
class PantryGroup {
  /// Creates a group.
  const new({required this.members, this.family});

  /// The staple, or null for a row that stands alone.
  final String? family;

  /// Its rows, largest stock first.
  final List<InventoryItem> members;

  /// More than one row under one staple.
  bool get isFamily => family != null && members.length > 1;

  /// The stock across every row.
  double get total => members.fold(0, (sum, m) => sum + m.quantity);

  /// The highest threshold any row set — a family runs low when the whole
  /// house is down to what one row would call low.
  double get threshold =>
      members.map((m) => m.effectiveThreshold).reduce((a, b) => a > b ? a : b);

  /// Out of every brand at once.
  bool get isOut => total <= 0;

  /// At or below [threshold] across every row.
  bool get isLow => total <= threshold;

  /// Every row is bought only now and then (ZAD_PLAN ٣.١٠): at zero it is
  /// not «ناقص». One staple row among them keeps the group a staple.
  bool get isOccasional => members.every((m) => m.isOccasional);

  /// Out and worth saying so: [isOut] for anything but an occasional item.
  bool get isShortOut => isOut && !isOccasional;

  /// Low and worth saying so: [isLow] for anything but an occasional item.
  bool get isShortLow => isLow && !isOccasional;

  /// What the shopping list and the shortage banner call it: the staple
  /// («مياه»), or the row's own name. Always the staple's one spelling, never
  /// the largest row's: a list line named «ماء» one day and «مياه» the next
  /// would be two lines for one need.
  String get name => isFamily ? family! : members.first.itemName;

  /// The one row standing for the whole family on a list: the largest row,
  /// renamed to [name] and carrying [total].
  InventoryItem get representative => isFamily
      ? members.first.copyWith(itemName: name, quantity: total)
      : members.first;
}

/// [items] as stock groups, in the order their first row appears.
List<PantryGroup> groupPantry(List<InventoryItem> items) {
  final byFamily = <String, List<InventoryItem>>{};
  final order = <Object>[];
  for (final item in items) {
    final family = productFamilyOf(item.itemName);
    if (family == null) {
      order.add(item);
      continue;
    }
    final members = byFamily[family];
    if (members == null) {
      byFamily[family] = <InventoryItem>[item];
      order.add(family);
    } else {
      members.add(item);
    }
  }
  return <PantryGroup>[
    for (final entry in order)
      if (entry is InventoryItem)
        PantryGroup(members: <InventoryItem>[entry])
      else
        PantryGroup(
          family: entry as String,
          members: byFamily[entry]!
            ..sort((a, b) => b.quantity.compareTo(a.quantity)),
        ),
  ];
}

/// Shopping lines that are one need: a staple's brands, or a single line.
class ShoppingGroup {
  /// Creates a group.
  const new({required this.lines, this.family});

  /// The staple, or null for a line that stands alone.
  final String? family;

  /// Its lines, in list order.
  final List<ShoppingItem> lines;

  /// More than one line under one staple.
  bool get isFamily => family != null && lines.length > 1;

  /// What the list calls it: the staple, or the line's own name.
  String get name => isFamily ? family! : lines.first.itemName;

  /// Every line ticked.
  bool get allPurchased => lines.every((l) => l.isPurchased);
}

/// [lines] as needs: the owner's list held seven lines of water — five
/// brands, «عبوة مياه» and «كرتونة ماية» — each with its own tick, over
/// lines from August (2026-10-01). A staple's lines are one group, placed
/// where its first line was.
List<ShoppingGroup> groupShoppingLines(Iterable<ShoppingItem> lines) {
  final byFamily = <String, List<ShoppingItem>>{};
  final order = <Object>[];
  for (final line in lines) {
    final family = productFamilyOf(line.itemName);
    if (family == null) {
      order.add(line);
      continue;
    }
    final members = byFamily[family];
    if (members == null) {
      byFamily[family] = <ShoppingItem>[line];
      order.add(family);
    } else {
      members.add(line);
    }
  }
  return <ShoppingGroup>[
    for (final entry in order)
      if (entry is ShoppingItem)
        ShoppingGroup(lines: <ShoppingItem>[entry])
      else
        ShoppingGroup(family: entry as String, lines: byFamily[entry]!),
  ];
}

/// How much of [name] the house holds, or null when the pantry has none of
/// it: the staple across every brand, or the rows with the same name.
({double total, bool isLow})? pantryStockFor(
  String name,
  List<InventoryItem> pantry,
) {
  final family = productFamilyOf(name);
  final rows = <InventoryItem>[
    for (final item in pantry)
      if (family != null
          ? productFamilyOf(item.itemName) == family
          : normalizeItemName(item.itemName) == normalizeItemName(name))
        item,
  ];
  if (rows.isEmpty) return null;
  final group = PantryGroup(members: rows, family: family);
  if (group.total <= 0) return null;
  return (total: group.total, isLow: group.isLow);
}
