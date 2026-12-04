// The chef's kitchen: it renders Zado in a toque with his apron, a tap on him
// or on the pot makes him answer with one line, and under reduced motion it
// holds still (the line still shows).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/recipes/presentation/chef_world_scene.dart';
import 'package:zad/shared/orb/domain/companion_state.dart';

import '../../support/quiet_household.dart';

void main() {
  Future<void> pump(WidgetTester tester, {required bool still}) async {
    tester.view.physicalSize = const Size(1080, 2400);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      ProviderScope(
        overrides: quietOrbOverrides,
        child: MaterialApp(
          theme: ZadTheme.light(),
          locale: const Locale('ar'),
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: still),
            child: child!,
          ),
          home: const Scaffold(
            body: ChefKitchenStage(cooking: false, mood: CompanionState.happy),
          ),
        ),
      ),
    );
  }

  final lineFinder = find.byKey(const ValueKey<String>('chef-line'));

  testWidgets('renders the kitchen with Zado and the pot to tap', (
    tester,
  ) async {
    await pump(tester, still: false);
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.bySemanticsLabel('زادو الشيف'), findsOneWidget);
    expect(find.bySemanticsLabel('حلة الشيف'), findsOneWidget);
    expect(lineFinder, findsNothing);
    // The loop runs: a frame is always scheduled.
    expect(tester.binding.hasScheduledFrame, isTrue);
  });

  testWidgets('a tap on Zado tosses, then tastes, each with a line', (
    tester,
  ) async {
    await pump(tester, still: false);
    await tester.tap(find.bySemanticsLabel('زادو الشيف'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(lineFinder, findsOneWidget);
    expect(find.text('هوب! قلبتها في الهوا'), findsOneWidget);

    await tester.pump(const Duration(seconds: 4));
    expect(lineFinder, findsNothing);

    await tester.tap(find.bySemanticsLabel('زادو الشيف'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('ممم… محتاجة رشة ملح'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('a tap on the pot pops its lid with the pot line', (
    tester,
  ) async {
    await pump(tester, still: false);
    await tester.tap(find.bySemanticsLabel('حلة الشيف'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('الحلة بتغلي… والريحة تجنن'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    expect(lineFinder, findsNothing);
  });

  testWidgets('with reduced motion it is static and a tap only shows a line', (
    tester,
  ) async {
    await pump(tester, still: true);
    await tester.pumpAndSettle();
    expect(tester.binding.hasScheduledFrame, isFalse);

    await tester.tap(find.bySemanticsLabel('حلة الشيف'));
    await tester.pump();
    expect(lineFinder, findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    expect(lineFinder, findsNothing);
    await tester.pumpAndSettle();
    expect(tester.binding.hasScheduledFrame, isFalse);
  });
}
