import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/inventory/domain/starter_essentials.dart';
import 'package:zad/features/inventory/presentation/pantry_starter_card.dart';
import 'package:zad/shared/inventory/application/pantry_controller.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';
import 'package:zad/shared/navigation/zad_screens.dart';

import '../../../support/quiet_household.dart';

class _Pantry extends QuietPantry {
  new(this.added);

  final List<String> added;

  @override
  Future<void> add({
    required String itemName,
    double quantity = 1,
    String? unit,
    String? category,
    double? lowStockThreshold,
    DateTime? expiryDate,
    String? memberId,
  }) async {
    added.add(itemName);
  }
}

void main() {
  late ZadL10n l;
  setUpAll(() async => l = await ZadL10n.delegate.load(const Locale('ar')));

  final items = starterEssentials('EG');
  final first = items.first.name;

  Future<List<String>> pump(WidgetTester tester) async {
    final added = <String>[];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          pantryControllerProvider.overrideWith(() => _Pantry(added)),
          accountCountryProvider.overrideWithValue('EG'),
        ],
        child: const MaterialApp(
          locale: Locale('ar'),
          localizationsDelegates: ZadL10n.localizationsDelegates,
          supportedLocales: ZadL10n.supportedLocales,
          home: Scaffold(
            body: SingleChildScrollView(child: PantryStarterCard()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return added;
  }

  testWidgets('tapping a staple chip unticks it', (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(ValueKey<String>('starter-$first')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<FilterChip>(find.byKey(ValueKey<String>('starter-$first')))
          .selected,
      isFalse,
    );
  });

  testWidgets('add adds every ticked staple and not the unticked one', (
    tester,
  ) async {
    final added = await pump(tester);
    await tester.tap(find.byKey(ValueKey<String>('starter-$first')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('starter-add')));
    await tester.pumpAndSettle();
    expect(added, items.skip(1).map((i) => i.name).toList());
  });

  testWidgets('the receipt link opens the camera', (tester) async {
    final opened = <String>[];
    ZadScreens.openZadCamera = (_) async => opened.add('camera');
    await pump(tester);
    await tester.tap(find.text(l.pantryStarterReceipt));
    await tester.pumpAndSettle();
    expect(opened, <String>['camera']);
  });

  testWidgets('the shelf link opens the pantry photo sheet', (tester) async {
    final opened = <String>[];
    ZadScreens.showPantryPhotoSheet = (_) async => opened.add('shelf');
    await pump(tester);
    await tester.tap(find.text(l.pantryStarterShelf));
    await tester.pumpAndSettle();
    expect(opened, <String>['shelf']);
  });
}
