// The chef's hero scene: the kitchen paints at every hour of the day on a
// 360x640 phone at text scale 1.3 without overflow, with the reduced-motion
// variant holding still.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/recipes/presentation/chef_world_scene.dart';
import 'package:zad/shared/orb/domain/companion_state.dart';

import '../../support/quiet_household.dart';

Future<void> _pump(
  WidgetTester tester, {
  required int hour,
  required bool still,
  bool cooking = false,
}) async {
  tester.view
    ..physicalSize = const Size(360, 640)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: quietOrbOverrides,
      child: MaterialApp(
        theme: ZadTheme.light(),
        locale: const Locale('ar'),
        supportedLocales: ZadL10n.supportedLocales,
        localizationsDelegates: ZadL10n.localizationsDelegates,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            disableAnimations: still,
            textScaler: const TextScaler.linear(1.3),
          ),
          child: child!,
        ),
        home: Scaffold(
          body: ChefKitchenStage(
            cooking: cooking,
            mood: CompanionState.happy,
            hour: hour,
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  for (final hour in <int>[6, 12, 18, 23]) {
    testWidgets('paints at hour $hour without overflow', (tester) async {
      await _pump(tester, hour: hour, still: false, cooking: hour.isEven);
      expect(tester.takeException(), isNull);
      expect(find.byType(CustomPaint), findsWidgets);
      expect(find.bySemanticsLabel('زادو الشيف'), findsOneWidget);
    });
  }

  testWidgets('holds still under reduced motion', (tester) async {
    await _pump(tester, hour: 19, still: true);
    expect(tester.takeException(), isNull);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });
}
