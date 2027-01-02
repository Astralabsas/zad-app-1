import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/inventory/presentation/pantry_merge.dart';
import 'package:zad/shared/inventory/application/pantry_controller.dart';
import 'package:zad/shared/inventory/application/shopping_controller.dart';
import 'package:zad/shared/inventory/data/product_names_repository.dart';
import 'package:zad/shared/inventory/domain/inventory_item.dart';

import '../../../support/quiet_household.dart';

const InventoryItem _milk = InventoryItem(
  id: 'a',
  userId: 'u1',
  itemName: 'حليب',
  quantity: 1,
);
const InventoryItem _laban = InventoryItem(
  id: 'b',
  userId: 'u1',
  itemName: 'لبن',
  quantity: 1,
);

void main() {
  late List<(String, String)> merges;
  late List<(String, String)> notSame;
  late bool? merged;

  Future<void> pump(WidgetTester tester) async {
    merges = <(String, String)>[];
    notSame = <(String, String)>[];
    merged = null;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          pantryControllerProvider.overrideWith(
            () => QuietPantry(
              const PantryView(items: <InventoryItem>[_milk, _laban]),
            ),
          ),
          shoppingControllerProvider.overrideWith(QuietShopping.new),
          productMergeProvider.overrideWithValue((keep, other) async {
            merges.add((keep, other));
          }),
          productNotSameProvider.overrideWithValue((a, b) async {
            notSame.add((a, b));
          }),
        ],
        child: MaterialApp(
          theme: ZadTheme.light(),
          locale: const Locale('ar'),
          localizationsDelegates: ZadL10n.localizationsDelegates,
          supportedLocales: ZadL10n.supportedLocales,
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) => TextButton(
                onPressed: () async =>
                    merged = await showPantryMerge(context, ref, _milk),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  Finder inDialog(Type type) => find.descendant(
    of: find.byType(AlertDialog),
    matching: find.byType(type),
  );

  testWidgets('choosing the other name and the kept name merges them', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(
      find.byKey(const ValueKey<String>('pantry-merge-with-لبن')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey<String>('pantry-merge-keep-لبن')),
    );
    await tester.pumpAndSettle();
    expect(merges, [('لبن', 'حليب')]);
    expect(merged, isTrue);
  });

  testWidgets('«not the same» records the pair and merges nothing', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(
      find.byKey(const ValueKey<String>('pantry-merge-with-لبن')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey<String>('pantry-merge-not-same')),
    );
    await tester.pumpAndSettle();
    expect(notSame, [('حليب', 'لبن')]);
    expect(merges, isEmpty);
    expect(merged, isFalse);
  });

  testWidgets('cancel in the keep dialog merges nothing', (tester) async {
    await pump(tester);
    await tester.tap(
      find.byKey(const ValueKey<String>('pantry-merge-with-لبن')),
    );
    await tester.pumpAndSettle();
    await tester.tap(inDialog(TextButton).first);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(merges, isEmpty);
    expect(notSame, isEmpty);
    expect(merged, isFalse);
  });
}
