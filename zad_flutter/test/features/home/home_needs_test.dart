// One definition of "what the house needs" for every Today card.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/features/home/presentation/home_needs.dart';
import 'package:zad/shared/inventory/application/pantry_controller.dart';
import 'package:zad/shared/inventory/application/shopping_controller.dart';
import 'package:zad/shared/inventory/domain/inventory_item.dart';
import 'package:zad/shared/inventory/domain/shopping_item.dart';
import 'package:zad/shared/inventory/domain/shortage.dart';

import '../../support/quiet_household.dart';

class _Shopping extends QuietShopping {
  new(this.items);
  final List<ShoppingItem> items;
  @override
  ShoppingView build() => ShoppingView(items: items);
}

Shortage _out(String name) => Shortage(
  item: InventoryItem(id: name, userId: 'u', itemName: name, quantity: 0),
  reason: ShortageReason.outOfStock,
);

List<String> _needs(List<ShoppingItem> list, List<Shortage> shortages) {
  final c = ProviderContainer(
    overrides: [
      shoppingControllerProvider.overrideWith(() => _Shopping(list)),
      pantryControllerProvider.overrideWith(
        () => QuietPantry(PantryView(shortages: shortages)),
      ),
    ],
  );
  addTearDown(c.dispose);
  return c.read(homeNeedsProvider);
}

void main() {
  test('rice at 0 in the pantry, empty list: one need', () {
    expect(_needs(const [], [_out('رز')]), ['رز']);
  });

  test('running low is a need too, as the kitchen of the house says', () {
    const lentils = Shortage(
      item: InventoryItem(id: 'l', userId: 'u', itemName: 'عدس', quantity: 1),
      reason: ShortageReason.runningLow,
    );
    expect(_needs(const [], [lentils]), ['عدس']);
  });

  test('same item on the list and in the pantry counts once', () {
    final list = [const ShoppingItem(id: '1', userId: 'u', itemName: 'رز')];
    expect(_needs(list, [_out('رز')]), ['رز']);
  });
}
