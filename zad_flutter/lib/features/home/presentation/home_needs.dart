import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/shared/inventory/application/pantry_controller.dart';
import 'package:zad/shared/inventory/application/shopping_controller.dart';
import 'package:zad/shared/inventory/domain/receipt_intake.dart';

/// What the house needs, one definition for every Today card: the shopping
/// list's outstanding lines, then every pantry shortage that is not already on
/// that list (same name once). All of them, as the house's kitchen counts them:
/// with only the urgent ones the card said «مفيش نواقص» under a kitchen that
/// was short of one.
final homeNeedsProvider = Provider<List<String>>((ref) {
  final outstanding = ref.watch(
    shoppingControllerProvider.select((v) => v.outstanding),
  );
  final shortages = ref.watch(
    pantryControllerProvider.select((v) => v.shortages),
  );
  final seen = <String>{};
  return <String>[
    for (final s in outstanding)
      if (seen.add(normalizeItemName(s.itemName))) s.itemName,
    for (final s in shortages)
      if (seen.add(normalizeItemName(s.item.itemName))) s.item.itemName,
  ];
});
