// The dish photo: the server's `image` object is read only when it has an https
// picture, its page and a photographer; and the recipe page shows the credit.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/components/zad_network_image.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/features/recipes/application/dish_photo_provider.dart';
import 'package:zad/features/recipes/application/recipes_controller.dart';
import 'package:zad/features/recipes/domain/dish_photo.dart';
import 'package:zad/features/recipes/domain/recipe.dart';
import 'package:zad/features/recipes/presentation/recipe_detail_screen.dart';

import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/budget/application/budget_controller.dart';

import '../../support/quiet_household.dart';

class _Recipes extends RecipesController {
  @override
  RecipesView build() => const RecipesView();

  @override
  List<String> toBuy(Recipe recipe) => recipe.missing;
}

class _Budget extends BudgetController {
  @override
  BudgetView build() => const BudgetView();
}

void main() {
  test('fromJson needs an https picture, its page and a photographer', () {
    final ok = DishPhoto.fromJson(<String, dynamic>{
      'url': 'https://images.pexels.com/a.jpg',
      'photo_url': 'https://www.pexels.com/photo/a-1/',
      'photographer': ' Daria ',
      'photographer_url': 'https://www.pexels.com/@daria',
    });
    expect(ok?.photographer, 'Daria');
    expect(ok?.photographerUrl, 'https://www.pexels.com/@daria');
    expect(DishPhoto.fromJson(null), isNull);
    expect(
      DishPhoto.fromJson(<String, dynamic>{
        'url': 'http://x/a.jpg',
        'photo_url': 'https://www.pexels.com/photo/a-1/',
        'photographer': 'A',
      }),
      isNull,
    );
    expect(
      DishPhoto.fromJson(<String, dynamic>{
        'url': 'https://x/a.jpg',
        'photo_url': 'https://evil.example/photo',
        'photographer': 'A',
      }),
      isNull,
    );
    expect(
      DishPhoto.fromJson(<String, dynamic>{
        'url': 'https://x/a.jpg',
        'photo_url': 'https://www.pexels.com/photo/a-1/',
        'photographer': ' ',
      }),
      isNull,
    );
  });

  Future<void> open(WidgetTester tester, DishPhoto? photo) async {
    ZadNetworkImage.diskCache = false;
    tester.view.physicalSize = const Size(1080, 2400);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...quietHouseholdOverrides,
          adsAllowedProvider.overrideWithValue(false),
          recipesControllerProvider.overrideWith(_Recipes.new),
          budgetControllerProvider.overrideWith(_Budget.new),
          dishPhotoProvider.overrideWith((ref, name) async => photo),
        ],
        child: MaterialApp(
          theme: ZadTheme.light(),
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: RecipeDetailPage(
                recipe: Recipe(name: 'كشري', steps: <String>['سلّق الرز']),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  testWidgets('shows the credit under the photo', (tester) async {
    await open(
      tester,
      const DishPhoto(
        url: 'https://images.pexels.com/a.jpg',
        photographer: 'Daria',
        photoUrl: 'https://www.pexels.com/photo/a-1/',
      ),
    );
    expect(find.textContaining('Daria'), findsOneWidget);
    expect(find.textContaining('Pexels'), findsOneWidget);
  });

  testWidgets('no photo: no credit, the page still builds', (tester) async {
    await open(tester, null);
    expect(find.textContaining('Pexels'), findsNothing);
    expect(find.text('كشري'), findsWidgets);
  });
}
