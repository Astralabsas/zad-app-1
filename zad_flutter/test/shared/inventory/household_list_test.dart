// The household's open list: one line per name, and what can wait when the
// basket is over the budget.

import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/inventory/domain/household_list.dart';
import 'package:zad/shared/inventory/domain/shopping_item.dart';

ShoppingItem _s(
  String id,
  String name, {
  String user = 'mom',
  double price = 0,
  ShoppingPriority p = ShoppingPriority.medium,
}) => ShoppingItem(
  id: id,
  userId: user,
  itemName: name,
  estimatedPrice: price,
  priority: p,
);

void main() {
  test('the same name from two members is one line, both ids tick', () {
    final h = householdList(<ShoppingItem>[
      _s('a', 'لبن'),
      _s('b', 'لبن ', user: 'dad'),
      _s('c', 'عيش'),
    ]);
    expect(h.lines.map((i) => i.id), <String>['a', 'c']);
    expect(h.twins['a'], <String>['a', 'b']);
    expect(h.total, isNull);
    expect(h.canWait, isEmpty);
  });

  test('over budget: lowest priority waits first, high never', () {
    final h = householdList(<ShoppingItem>[
      _s('h', 'دواء', price: 100, p: ShoppingPriority.high),
      _s('m', 'بسكويت', price: 50),
      _s('l', 'شوكولاتة', price: 40, p: ShoppingPriority.low),
    ], spendable: 150);
    expect(h.total, 190);
    expect(h.canWait, <String>{'l'});
    expect(
      householdList(<ShoppingItem>[
        _s('x', 'a', price: 10),
      ], spendable: 50).canWait,
      isEmpty,
    );
  });

  test('no figure for the budget, nothing is marked', () {
    final h = householdList(<ShoppingItem>[_s('m', 'بسكويت', price: 50)]);
    expect(h.canWait, isEmpty);
  });
}
