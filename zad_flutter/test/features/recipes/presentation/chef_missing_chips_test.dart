import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/recipes/presentation/chef_missing_chips.dart';
import 'package:zad/shared/inventory/application/shopping_controller.dart';

class _Shopping extends ShoppingController {
  new(this.added);

  final List<String> added;

  @override
  ShoppingView build() => const ShoppingView();

  @override
  Future<void> add(
    String itemName, {
    int quantity = 1,
    double estimatedPrice = 0,
    String? store,
  }) async {
    added.add(itemName);
  }
}

void main() {
  testWidgets('a missing ingredient chip puts it on the shopping list', (
    tester,
  ) async {
    final added = <String>[];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          shoppingControllerProvider.overrideWith(() => _Shopping(added)),
        ],
        child: const MaterialApp(
          locale: Locale('ar'),
          localizationsDelegates: ZadL10n.localizationsDelegates,
          supportedLocales: ZadL10n.supportedLocales,
          home: Scaffold(body: ChefMissingChips(names: <String>['بيض'])),
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey<String>('chef-missing-بيض')));
    await tester.pumpAndSettle();

    expect(added, <String>['بيض']);
  });
}
