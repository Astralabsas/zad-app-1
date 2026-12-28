// One ad per AI request (owner, 11/11): the recipe the chef writes carries an
// inline ad under its steps; while it loads (15/11: the wait carries the one
// ad, which the answer's ad then replaces) there is one; when it fails, none.

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/recipes/application/recipes_controller.dart';
import 'package:zad/features/recipes/domain/recipe.dart';
import 'package:zad/features/recipes/presentation/cook_along.dart';
import 'package:zad/features/recipes/presentation/recipe_detail_screen.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/ads/presentation/ai_wait_ad.dart';
import 'package:zad/shared/ads/presentation/inline_ad.dart';
import 'package:zad/shared/budget/application/budget_controller.dart';
import 'package:zad/shared/inventory/application/pantry_controller.dart';
import 'package:zad/shared/inventory/application/shopping_controller.dart';
import 'package:zad/shared/worlds/world_scaffold.dart';

import '../../support/quiet_household.dart';

class _Recipes extends RecipesController {
  final List<String> added = <String>[];

  @override
  RecipesView build() => const RecipesView();

  @override
  List<String> toBuy(Recipe recipe) => recipe.missing;

  @override
  Future<int> addMissingToList(Recipe recipe) async {
    final items = toBuy(recipe);
    added.addAll(items);
    return items.length;
  }
}

class _Budget extends BudgetController {
  @override
  BudgetView build() => const BudgetView();
}

void main() {
  var status = 200;
  var answer = 'المقادير:\n• بيض\n\nطريقة التحضير:\n1. اطبخ';
  Completer<void>? gate;
  // Built outside the tests: its auth client starts a timer the fake clock
  // would otherwise count as pending.
  final client = SupabaseClient(
    'https://example.supabase.co',
    'anon',
    httpClient: MockClient((request) async {
      await gate?.future;
      return http.Response(
        jsonEncode(<String, dynamic>{'ok': true, 'text': answer}),
        status,
        headers: <String, String>{'content-type': 'application/json'},
      );
    }),
  );

  late _Recipes recipes;

  Future<void> open(
    WidgetTester tester, {
    Recipe recipe = const Recipe(name: 'فطير'),
  }) async {
    recipes = _Recipes();
    tester.view.physicalSize = const Size(1080, 2400);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          ...quietOrbOverrides,
          adsAllowedProvider.overrideWithValue(false),
          supabaseClientProvider.overrideWithValue(client),
          recipesControllerProvider.overrideWith(() => recipes),
          pantryControllerProvider.overrideWith(QuietPantry.new),
          shoppingControllerProvider.overrideWith(QuietShopping.new),
          budgetControllerProvider.overrideWith(_Budget.new),
        ],
        child: MaterialApp(
          theme: ZadTheme.light(),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(body: RecipeDetailPage(recipe: recipe)),
          ),
        ),
      ),
    );
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
  }

  setUp(() {
    status = 200;
    gate = null;
    answer = 'المقادير:\n• بيض\n\nطريقة التحضير:\n1. اطبخ';
  });

  testWidgets('the chef recipe carries one inline ad, once it lands', (
    tester,
  ) async {
    gate = Completer<void>();
    await open(tester);
    await settle(tester);
    expect(find.text('شيف زاد يجهز لك الوصفة…'), findsOneWidget);
    expect(find.byType(ZadAiWaitAd), findsOneWidget);

    gate!.complete();
    await settle(tester);
    expect(find.text('اطبخ'), findsOneWidget);
    expect(find.byType(ZadInlineAd), findsOneWidget);
  });

  testWidgets('a recipe that failed to load shows no ad', (tester) async {
    status = 500;
    await open(tester);
    await settle(tester);
    expect(find.text('ماقدرتش أحمّل الوصفة'), findsOneWidget);
    expect(find.byType(ZadInlineAd), findsNothing);
  });

  testWidgets('the normal page is the chef world, with its sections', (
    tester,
  ) async {
    await open(tester);
    await settle(tester);
    expect(find.byType(ZadWorldScaffold), findsOneWidget);
    expect(find.byType(CookAlongView), findsNothing);
    // The title is the dish; the sections and the footer are on the page.
    expect(find.text('فطير'), findsOneWidget);
    expect(find.text('بيض'), findsOneWidget);
    expect(find.text('اطبخ'), findsOneWidget);
    expect(find.text('ابدأ الطبخ مع زاد'), findsOneWidget);
    // The inline ad sits in the scroll, never inside a button.
    expect(
      find.descendant(
        of: find.byType(FilledButton),
        matching: find.byType(ZadInlineAd),
      ),
      findsNothing,
    );
  });

  testWidgets('cook-along leaves the world scaffold and comes back', (
    tester,
  ) async {
    answer = 'المقادير:\n• بيض\n\nطريقة التحضير:\n1. اطبخ\n2. قدّم';
    await open(tester);
    await settle(tester);

    await tester.tap(find.text('ابدأ الطبخ مع زاد'));
    await tester.pump();
    expect(find.byType(CookAlongView), findsOneWidget);
    expect(find.byType(ZadWorldScaffold), findsNothing);

    await tester.tap(find.text('التالي'));
    await tester.pump();
    // A rebuild of the page keeps the step.
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('قدّم'), findsWidgets);
    expect(find.byType(CookAlongView), findsOneWidget);

    await tester.tap(find.byTooltip('خروج من الطبخ'));
    await tester.pump();
    expect(find.byType(CookAlongView), findsNothing);
    expect(find.byType(ZadWorldScaffold), findsOneWidget);
    expect(find.text('فطير'), findsOneWidget);
  });

  testWidgets('a failed load keeps the world and offers a retry', (
    tester,
  ) async {
    status = 500;
    await open(tester);
    await settle(tester);
    expect(find.byType(ZadWorldScaffold), findsOneWidget);
    expect(find.byType(OutlinedButton), findsOneWidget);
  });

  testWidgets('bottom shopping button adds only the same missing list', (
    tester,
  ) async {
    await open(
      tester,
      recipe: const Recipe(
        name: 'فطير',
        used: <String>['بيض'],
        missing: <String>['جبنة'],
        steps: <String>['اطبخ'],
      ),
    );
    await tester.pump();
    final label = tester
        .element(find.byType(RecipeDetailPage))
        .l10n
        .chefDetailAddToShopping;
    await tester.tap(find.widgetWithText(OutlinedButton, label));
    await tester.pump();
    expect(recipes.added, <String>['جبنة']);

    // With nothing missing, the bottom button is disabled.
    await open(
      tester,
      recipe: const Recipe(
        name: 'فطير',
        used: <String>['بيض'],
        steps: <String>['اطبخ'],
      ),
    );
    await tester.pump();
    final button = tester.widget<OutlinedButton>(
      find.widgetWithText(OutlinedButton, label),
    );
    expect(button.onPressed, isNull);
  });
}
