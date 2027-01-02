// The urgent recipe card: a tap anywhere on it asks to open the chat once.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/home/presentation/urgent_recipe_card.dart';

void main() {
  testWidgets('a tap on the card calls onOpenChat once', (tester) async {
    var opened = 0;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        localizationsDelegates: ZadL10n.localizationsDelegates,
        supportedLocales: ZadL10n.supportedLocales,
        home: Scaffold(
          body: UrgentRecipeCard(
            triggerItems: const ['بصل', 'طماطم'],
            onOpenChat: () => opened++,
          ),
        ),
      ),
    );
    await tester.tap(find.byType(UrgentRecipeCard));
    await tester.pump();
    expect(opened, 1);
  });
}
