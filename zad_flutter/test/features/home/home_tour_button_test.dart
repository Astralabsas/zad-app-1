// The «جولة» button on Home replays the tour; kids mode never sees it.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/home/presentation/home_tour_button.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/navigation/zad_screens.dart';

void main() {
  Future<void> pump(WidgetTester tester, {required bool kids}) =>
      tester.pumpWidget(
        ProviderScope(
          overrides: [kidsModeActiveProvider.overrideWithValue(kids)],
          child: const MaterialApp(
            locale: Locale('ar'),
            localizationsDelegates: ZadL10n.localizationsDelegates,
            supportedLocales: ZadL10n.supportedLocales,
            home: Scaffold(body: HomeTourButton()),
          ),
        ),
      );

  testWidgets('tap replays the tour', (tester) async {
    var opened = 0;
    ZadScreens.showGuidedTour = (_) async => opened++;
    await pump(tester, kids: false);
    await tester.tap(find.text('جولة'));
    expect(opened, 1);
  });

  testWidgets('kids mode shows nothing', (tester) async {
    await pump(tester, kids: true);
    expect(find.text('جولة'), findsNothing);
  });
}
