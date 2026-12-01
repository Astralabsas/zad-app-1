/// What the home is short of (pantry shortages, then the shopping list), as
/// the cards of the merged shopping block (home_shop_block.dart) show them.
///
/// The photo of a need is of the item, not of a product on sale («زيت» shows
/// oil, owner 2026-11-09). Its link is the account's own tagged Amazon search.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/l10n/app_language.dart';
import 'package:zad/shared/inventory/application/pantry_controller.dart';
import 'package:zad/shared/inventory/application/shopping_controller.dart';
import 'package:zad/shared/inventory/domain/product_family.dart';

/// One card: what is needed and why.
typedef AmazonNeed = ({String name, String reason});

/// How many cards the row holds.
const int kAmazonNeedsShown = 10;

String _key(String raw) => raw
    .trim()
    .toLowerCase()
    .replaceAll(RegExp('[أإآ]'), 'ا') // l10n: data
    .replaceAll('ة', 'ه') // l10n: data
    .replaceAll('ى', 'ي') // l10n: data
    .replaceAll(RegExp(r'\s+'), ' ');

/// What the home is short of, most urgent first: stocks that ran out, then
/// stocks running low (per stock, not per brand — product_family.dart), then
/// the unbought lines of the shopping list. Each name once.
List<AmazonNeed> amazonNeeds(WidgetRef ref) {
  final stock = groupPantry(ref.watch(pantryControllerProvider).items);
  final shopping = ref.watch(shoppingControllerProvider).items;
  final l10n = ref.watch(zadL10nProvider);
  final out = <AmazonNeed>[];
  final seen = <String>{};
  void add(String name, String reason) {
    final key = _key(name);
    if (key.isEmpty || !seen.add(key) || out.length >= kAmazonNeedsShown) {
      return;
    }
    out.add((name: name.trim(), reason: reason));
  }

  for (final g in stock) {
    if (g.isShortOut) add(g.name, l10n.amazonOut);
  }
  for (final g in stock) {
    if (!g.isOut && g.isShortLow) add(g.name, l10n.amazonLow);
  }
  for (final s in shopping) {
    if (!s.isPurchased) add(s.itemName, l10n.amazonOnList);
  }
  return out;
}
