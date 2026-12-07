// «ضروري / مهم / كمالي»: the rule, what it does to the shortages and the
// low-stock alert, and giving the choice back to Zad.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/inventory/data/restock_cycles.dart';
import 'package:zad/shared/inventory/domain/inventory_item.dart';
import 'package:zad/shared/inventory/domain/necessity.dart';
import 'package:zad/shared/inventory/domain/shopping_item.dart';
import 'package:zad/shared/inventory/domain/shortage.dart';
import 'package:zad/shared/notifications/application/smart_notifications.dart';

InventoryItem _row(
  String name, {
  double qty = 1,
  String? mode,
  bool history = false,
}) => InventoryItem(
  id: 'i-$name',
  userId: 'u',
  itemName: name,
  quantity: qty,
  lowStockThreshold: 2,
  restockMode: mode,
  occasionalByHistory: history,
);

void main() {
  group('the level', () {
    const essential = <String>{'milk'};

    test('the customer’s staple, then occasional, then the server’s set', () {
      expect(
        necessityOf(
          _row('herring', mode: restockStaple, history: true),
          essential,
        ),
        Necessity.essential,
      );
      expect(
        necessityOf(_row('Milk', mode: restockOccasional), essential),
        Necessity.luxury,
      );
      expect(
        necessityOf(_row('Milk', history: true), essential),
        Necessity.luxury,
      );
      expect(necessityOf(_row(' Milk '), essential), Necessity.essential);
      expect(necessityOf(_row('jam'), essential), Necessity.important);
    });

    test('a shopping line takes its pantry row’s level, else its name’s', () {
      final pantry = <InventoryItem>[_row('رنجة', mode: restockOccasional)];
      expect(
        necessityOfLine('رنجة', pantry, const <String>{'رنجة'}),
        Necessity.luxury,
      );
      expect(necessityOfLine('Milk', pantry, essential), Necessity.essential);
      expect(necessityOfLine('jam', pantry, essential), Necessity.important);
    });

    test('a staple’s brands: the line takes the highest of them', () {
      final water = <InventoryItem>[
        _row('ماء إيلان', mode: restockOccasional),
        _row('مياه نستله', mode: restockStaple),
      ];
      expect(
        necessityOfLine('مياه', water, const <String>{}),
        Necessity.essential,
      );
    });
  });

  group('shortages', () {
    final today = DateTime.utc(2026, 12, 7);

    test('an essential running low is high, and first within its reason', () {
      final shortages = shortagesIn(
        <InventoryItem>[_row('jam'), _row('milk'), _row('rice', qty: 0)],
        today: today,
        essential: const <String>{'milk'},
      );
      expect(shortages.map((s) => s.item.itemName), <String>[
        'rice',
        'milk',
        'jam',
      ]);
      expect(shortages[1].priority, ShoppingPriority.high);
      expect(shortages[2].priority, ShoppingPriority.medium);
    });

    test('a family is essential when one of its brands is', () {
      final shortages = shortagesIn(<InventoryItem>[
        _row('ماء إيلان'),
        _row('مياه نستله', mode: restockStaple),
      ], today: today);
      expect(shortages.single.priority, ShoppingPriority.high);
    });
  });

  test('the low-stock alert: essentials first, occasional never', () {
    final items = <InventoryItem>[
      _row('a'),
      _row('b', mode: restockOccasional),
      _row('c'),
      _row('d'),
      _row('milk'),
      _row('full', qty: 9),
    ];
    expect(
      lowStockAlertItems(items, const <String>{'milk'}).map((i) => i.itemName),
      <String>['milk', 'a', 'c'],
    );
  });

  test('the essential set comes from the same read as «not due»', () async {
    var reads = 0;
    final container = ProviderContainer.test(
      overrides: [
        itemCyclesProvider.overrideWith((ref) async {
          reads++;
          return <Object?>[
            <String, dynamic>{'item': 'Milk ', 'essential': true, 'due': true},
            <String, dynamic>{'item': 'jam', 'essential': false, 'due': false},
          ];
        }),
      ],
    );
    // The pantry controller's order: read before the answer, await «not
    // due», read again.
    expect(container.read(essentialItemsProvider), isEmpty);
    expect(await container.read(notYetDueProvider.future), <String>{'jam'});
    expect(container.read(essentialItemsProvider), <String>{'milk'});
    expect(reads, 1);
  });

  group('«تلقائي» on a row that had a word', () {
    test('sends an explicit null, kept while the row is queued', () {
      final cleared = _row(
        'milk',
        mode: restockStaple,
      ).withoutRestockMode().copyWith(itemName: 'milk', isPending: true);
      expect(cleared.toUpsertJson(), containsPair('restock_mode', null));
      final back = InventoryItem.fromJson(cleared.toCacheJson());
      expect(back.toUpsertJson(), containsPair('restock_mode', null));
      expect(
        back.copyWith(quantity: 3).toUpsertJson(),
        containsPair('restock_mode', null),
      );
    });

    test('a new word replaces the null, and a cleared cycle survives', () {
      final row = _row('milk').withoutRestockCycle().withoutRestockMode();
      expect(row.toUpsertJson(), containsPair('restock_cycle_days', null));
      expect(
        row.copyWith(restockMode: restockStaple).toUpsertJson(),
        containsPair('restock_mode', restockStaple),
      );
      expect(
        row.withoutRestockCycle().toUpsertJson(),
        containsPair('restock_mode', null),
      );
    });

    test('a row that never had a word still leaves it out', () {
      expect(_row('milk').toUpsertJson().containsKey('restock_mode'), isFalse);
    });
  });
}
