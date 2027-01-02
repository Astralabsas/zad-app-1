// A camera, not a gate: the real shopping list, for the promo short «باقي شي في البقالة؟».
@Tags(['screens-png'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/inventory/presentation/shopping_list_view.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/budget/application/budget_controller.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/data/family_repository.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/inventory/application/household_shopping_flag.dart';
import 'package:zad/shared/inventory/application/pantry_controller.dart';
import 'package:zad/shared/inventory/application/shopping_controller.dart';
import 'package:zad/shared/inventory/domain/shopping_item.dart';
import 'package:zad/shared/market/application/shown_currency.dart';
import 'package:zad/shared/modes/application/modes_controller.dart';

import '../support/fonts.dart';
import '../support/quiet_household.dart';

class _Family extends FamilyController {
  @override
  FamilyView build() => const FamilyView(
    status: InFamily(
      Family(
        id: 'f1',
        inviteCode: 'ZAD-1',
        members: <FamilyMember>[
          FamilyMember(
            id: 'm1',
            userId: 'me',
            role: FamilyRole.admin,
            alias: 'أم فهد',
          ),
        ],
      ),
    ),
    userId: 'me',
  );

  @override
  Future<void> refresh() async {}
}

class _Shopping extends ShoppingController {
  @override
  ShoppingView build() => ShoppingView(
    items: <ShoppingItem>[
      for (final name in <String>['خبز', 'حليب', 'بيض'])
        ShoppingItem(id: name, userId: 'me', itemName: name),
    ],
  );

  @override
  Future<void> refresh() async {}
}

class _Budget extends BudgetController {
  @override
  BudgetView build() => const BudgetView();
}

void main() {
  setUpAll(loadZadFonts);

  testWidgets('shopping list', (tester) async {
    tester.view
      ..physicalSize = const Size(1080, 4200)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    debugDisableShadows = false;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...quietOrbOverrides,
          pantryControllerProvider.overrideWith(QuietPantry.new),
          modesControllerProvider.overrideWith(QuietModes.new),
          supabaseClientProvider.overrideWithValue(quietSupabase),
          adsAllowedProvider.overrideWithValue(false),
          shownCurrencyProvider.overrideWithValue('ر.س'),
          familyControllerProvider.overrideWith(_Family.new),
          householdShoppingFlagProvider.overrideWith((ref) => true),
          shoppingControllerProvider.overrideWith(_Shopping.new),
          budgetControllerProvider.overrideWith(_Budget.new),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ZadTheme.light(),
          locale: const Locale('ar', 'SA'),
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: const [
            ZadL10n.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: const Scaffold(body: ShoppingListView()),
        ),
      ),
    );
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 400));
    }
    expect(find.text('حليب'), findsWidgets);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('out/shopping.png'),
    );
    debugDisableShadows = true;
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  });
}
