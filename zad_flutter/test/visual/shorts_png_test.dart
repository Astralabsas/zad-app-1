// A camera, not a gate: the real recipes and prices screens, for the promo shorts.
@Tags(['screens-png'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/prices/application/live_market_controller.dart';
import 'package:zad/features/prices/application/prices_controller.dart';
import 'package:zad/features/prices/presentation/prices_screen.dart';
import 'package:zad/features/recipes/application/recipes_controller.dart';
import 'package:zad/features/recipes/domain/recipe.dart';
import 'package:zad/features/recipes/presentation/recipes_view.dart' as ui;
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/budget/application/budget_controller.dart';
import 'package:zad/shared/inventory/application/pantry_controller.dart';
import 'package:zad/shared/inventory/application/shopping_controller.dart';
import 'package:zad/shared/inventory/domain/inventory_item.dart';
import 'package:zad/shared/market/application/shown_currency.dart';
import 'package:zad/shared/market/domain/market.dart';
import 'package:zad/shared/prices/data/prices_repository.dart';
import 'package:zad/shared/prices/domain/prices.dart';

import '../support/fonts.dart';
import '../support/quiet_household.dart';

InventoryItem _stock(String name, double qty) =>
    InventoryItem(id: name, userId: 'u', itemName: name, quantity: qty);

final List<InventoryItem> _kitchen = <InventoryItem>[
  _stock('دجاج', 1),
  _stock('رز', 2),
  _stock('طماطم', 4),
  _stock('بصل', 3),
];

class _Recipes extends RecipesController {
  @override
  RecipesView build() => RecipesView(
    suggestions: ChefSuggestions(
      text: 'عندك دجاج ورز وطماطم... ابدأ بالكبسة.',
      fetchedAt: DateTime.utc(2026, 12, 28),
      pantrySignature: pantrySignature(_kitchen),
      recipes: const <Recipe>[
        Recipe(
          name: 'كبسة دجاج',
          prepMinutes: 60,
          used: <String>['دجاج', 'رز', 'طماطم', 'بصل'],
          steps: <String>['حمّر البصل', 'أضف الدجاج', 'أضف الرز', 'قدّم'],
          fromInventory: true,
        ),
      ],
    ),
  );
}

class _Pantry extends PantryController {
  @override
  PantryView build() => PantryView(items: _kitchen);

  @override
  Future<void> refresh({bool force = false}) async {}
}

class _Shopping extends ShoppingController {
  @override
  ShoppingView build() => const ShoppingView();

  @override
  Future<void> refresh() async {}
}

class _Budget extends BudgetController {
  @override
  BudgetView build() => const BudgetView();
}

final Market _saudi = marketFor('SA')!;

class _Prices extends PricesController {
  @override
  PricesView build() => PricesView(
    market: _saudi,
    snapshot: CheapestSnapshot(
      currency: _saudi.currency,
      rows: const <CheapestPrice>[
        CheapestPrice(
          itemName: 'صلصة طماطم',
          minPrice: 4,
          avgPrice: 5.5,
          reports: 3,
          location: 'الرياض',
        ),
      ],
      fetchedAt: DateTime.utc(2026, 12, 28),
    ),
    queued: const <QueuedReport>[],
    leaderboard: const <LeaderboardRow>[],
  );

  @override
  Future<void> refresh() async {}
}

class _Live extends LiveMarketController {
  @override
  LiveMarketView build() => const LiveMarketView(
    prices: <MarketPriceItem>[],
    fetchState: LiveFetchState.idle,
  );
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting();
    await loadZadFonts();
  });

  Future<void> shoot(
    WidgetTester tester,
    String name,
    Widget home,
    List<Override> overrides,
    String expected,
  ) async {
    tester.view
      ..physicalSize = const Size(1080, 3600)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    debugDisableShadows = false;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...quietOrbOverrides,
          adsAllowedProvider.overrideWithValue(false),
          shownCurrencyProvider.overrideWithValue('ر.س'),
          ...overrides,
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
          home: home,
        ),
      ),
    );
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump(const Duration(milliseconds: 400));
    }
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('out/$name.png'),
    );
    expect(find.textContaining(expected), findsWidgets);
    debugDisableShadows = true;
  }

  testWidgets('recipes', (tester) async {
    await shoot(tester, 'recipes', const Scaffold(body: ui.RecipesView()), [
      recipesControllerProvider.overrideWith(_Recipes.new),
      pantryControllerProvider.overrideWith(_Pantry.new),
      shoppingControllerProvider.overrideWith(_Shopping.new),
      budgetControllerProvider.overrideWith(_Budget.new),
    ], 'كبسة دجاج');
  });

  testWidgets('prices', (tester) async {
    await shoot(tester, 'prices', const PricesScreen(), [
      pricesControllerProvider.overrideWith(_Prices.new),
      liveMarketControllerProvider.overrideWith(_Live.new),
    ], 'صلصة طماطم');
  });
}
