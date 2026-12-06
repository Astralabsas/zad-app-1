// The painted plates: every kind builds at 360x640 with text scale 1.3 with no
// overflow, the kind follows the dish's name, and a recipe without a picture
// shows the plate.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/features/recipes/domain/recipe.dart';
import 'package:zad/features/recipes/presentation/chef_dish_plate.dart';

void main() {
  test('the kind follows the name', () {
    expect(dishKindFor('كشري'), DishKind.rice);
    expect(dishKindFor('دجاج مشوي'), DishKind.grilled);
    expect(dishKindFor('مكرونة بشاميل'), DishKind.pasta);
    expect(dishKindFor('سلطة خضار'), DishKind.salad);
    expect(dishKindFor('شوربة عدس'), DishKind.soup);
    expect(dishKindFor('أم علي'), DishKind.dessert);
    expect(dishKindFor('شكشوكة'), DishKind.stew);
  });

  testWidgets('every plate builds without overflow', (tester) async {
    tester.view
      ..physicalSize = const Size(360, 640)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(1.3)),
          child: child!,
        ),
        home: Scaffold(
          body: SingleChildScrollView(
            child: Wrap(
              children: <Widget>[
                for (final k in DishKind.values)
                  ChefDishPlate(kind: k),
                for (final n in <String>['كشري', 'شكشوكة'])
                  SizedBox(
                    width: 300,
                    height: 132,
                    child: ChefDishPicture(recipe: Recipe(name: n)),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(
      find.byType(ChefDishPlate),
      findsNWidgets(DishKind.values.length + 2),
    );
  });
}
