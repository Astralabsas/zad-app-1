/// «اختيارات الشيف»: which of the chef's own recipes to put first, and the one
/// line that says why.
///
/// Nothing here cooks or computes a budget. The recipes are the server's
/// answer (it already weighed the customer's taste, diet, family size and the
/// season); this only reads the facts that answer and the phone already hold
/// side by side — what is about to expire, what is trending today, what the
/// customer liked — and names the strongest one per recipe.
library;

import 'package:zad/features/recipes/domain/recipe.dart';
import 'package:zad/shared/inventory/domain/inventory_item.dart';
import 'package:zad/shared/inventory/domain/receipt_intake.dart';

/// Why a recipe is a pick, strongest first.
enum ChefPickReason {
  /// It uses something in the pantry that is about to expire.
  expiring,

  /// One of its ingredients is what households are buying today.
  trendItem,

  /// The server flagged it as a dish people are cooking these days.
  trending,

  /// The customer liked it before.
  liked,

  /// It can be made from what is in the pantry.
  pantry,

  /// Nothing sharper to say.
  plain,
}

/// One recipe and its reason.
class ChefPick {
  /// Creates a pick.
  const new({
    required this.recipe,
    required this.reason,
    this.names = const [],
  });

  /// The recipe.
  final Recipe recipe;

  /// Why it is first.
  final ChefPickReason reason;

  /// The ingredient names the reason is about (at most two), for the line.
  final List<String> names;

  /// What the customer still has to get.
  List<String> get missing => recipe.missing;
}

/// Days ahead that count as «about to expire».
const int kChefExpiringDays = 5;

/// The picks, [limit] at most, best reason first. Recipes the customer
/// disliked are never picked; a weekly plan's days are not picks.
List<ChefPick> chefPicks({
  required List<Recipe> recipes,
  required List<InventoryItem> pantry,
  required DateTime today,
  List<String> trends = const <String>[],
  Map<String, bool> ratings = const <String, bool>{},
  int limit = 6,
}) {
  final expiring = <String>[
    for (final i in pantry)
      if (i.quantity > 0 &&
          (i.daysUntilExpiry(today) ?? kChefExpiringDays + 1) <=
              kChefExpiringDays)
        i.itemName,
  ];

  bool uses(Recipe r, String name) =>
      <String>[...r.used, ...r.missing].any((x) => itemNamesMatch(x, name));

  ChefPick judge(Recipe r) {
    final soon = <String>[
      for (final name in expiring)
        if (uses(r, name)) name,
    ];
    if (soon.isNotEmpty) {
      return ChefPick(
        recipe: r,
        reason: ChefPickReason.expiring,
        names: soon.take(2).toList(),
      );
    }
    final hot = trends.where((t) => uses(r, t)).take(1).toList();
    if (hot.isNotEmpty) {
      return ChefPick(recipe: r, reason: ChefPickReason.trendItem, names: hot);
    }
    if (r.trending) {
      return ChefPick(recipe: r, reason: ChefPickReason.trending);
    }
    if (ratings[r.name] ?? false) {
      return ChefPick(recipe: r, reason: ChefPickReason.liked);
    }
    if (r.fromInventory && r.used.isNotEmpty) {
      return ChefPick(
        recipe: r,
        reason: ChefPickReason.pantry,
        names: r.used.take(2).toList(),
      );
    }
    return ChefPick(recipe: r, reason: ChefPickReason.plain);
  }

  final judged = <ChefPick>[
    for (final r in recipes)
      if (r.day == null && ratings[r.name] != false) judge(r),
  ];
  // A stable sort: recipes of one reason keep the server's order.
  final ranked = <ChefPick>[
    for (final reason in ChefPickReason.values)
      ...judged.where((p) => p.reason == reason),
  ];
  return ranked.take(limit).toList();
}
