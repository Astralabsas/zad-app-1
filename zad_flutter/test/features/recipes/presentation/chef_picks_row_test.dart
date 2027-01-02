import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/recipes/domain/chef_picks.dart';
import 'package:zad/features/recipes/domain/recipe.dart';
import 'package:zad/features/recipes/presentation/chef_picks_row.dart';

void main() {
  Future<List<Recipe>> tapCards(
    WidgetTester tester,
    List<ChefPick> picks,
  ) async {
    final opened = <Recipe>[];
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        localizationsDelegates: ZadL10n.localizationsDelegates,
        supportedLocales: ZadL10n.supportedLocales,
        home: Scaffold(
          body: ChefPicksRow(
            picks: picks,
            onOpen: opened.add,
            photoBuilder: (_) => const SizedBox.shrink(),
          ),
        ),
      ),
    );
    for (final p in picks) {
      await tester.tap(find.text(p.recipe.name));
      await tester.pump();
    }
    return opened;
  }

  testWidgets('tapping a pick card opens that recipe', (tester) async {
    const pick = ChefPick(
      recipe: Recipe(name: 'شوربة عدس'),
      reason: ChefPickReason.plain,
    );
    final opened = await tapCards(tester, [pick]);
    expect(opened.map((r) => r.name), ['شوربة عدس']);
  });

  testWidgets('each pick card opens its own recipe', (tester) async {
    final picks = <ChefPick>[
      const ChefPick(
        recipe: Recipe(name: 'فول'),
        reason: ChefPickReason.plain,
      ),
      const ChefPick(
        recipe: Recipe(name: 'كشري'),
        reason: ChefPickReason.expiring,
        names: <String>['طماطم'],
      ),
    ];
    final opened = await tapCards(tester, picks);
    expect(opened.map((r) => r.name), ['فول', 'كشري']);
  });
}
