// The day plan card's option rows: a tap picks that option, and an applied
// plan picks nothing. «موافق» calls the zad-brain edge function, so it is not
// tapped here.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/brain/data/day_plan_card_remote.dart';
import 'package:zad/features/brain/presentation/day_plan_card.dart';
import 'package:zad/features/home/presentation/occasion_card.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';

import '../../support/quiet_household.dart';

DayPlanCard _card({bool applied = false}) => DayPlanCard(
  day: '2027-01-01',
  conflicts: const <String>[],
  locked: false,
  planKey: 'k',
  applied: applied,
  reason: 'أوفر وقت',
  options: const <DayPlanOption>[
    DayPlanOption(label: 'أ', recommended: false),
    DayPlanOption(label: 'ب', recommended: true, detail: '50 جنيه'),
  ],
);

Future<void> _show(WidgetTester tester, DayPlanCard card) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...quietOrbOverrides,
        adsAllowedProvider.overrideWithValue(false),
        kidsModeActiveProvider.overrideWithValue(false),
        dayPlanCardProvider.overrideWith((ref) async => card),
        occasionTodayProvider.overrideWithValue(null),
      ],
      child: MaterialApp(
        theme: ZadTheme.light(),
        locale: const Locale('ar'),
        supportedLocales: ZadL10n.supportedLocales,
        localizationsDelegates: ZadL10n.localizationsDelegates,
        home: const Scaffold(
          body: SingleChildScrollView(child: DayPlanCardView()),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
}

Finder _checkedIn(int option) => find.descendant(
  of: find.byKey(ValueKey<String>('day-plan-option-$option')),
  matching: find.byIcon(Icons.radio_button_checked),
);

void main() {
  testWidgets('a tap on an option row picks that option', (tester) async {
    await _show(tester, _card());
    expect(_checkedIn(0), findsNothing);
    await tester.tap(find.byKey(const ValueKey<String>('day-plan-option-0')));
    await tester.pump();
    expect(_checkedIn(0), findsOneWidget);
    expect(_checkedIn(1), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('day-plan-agree')),
      findsOneWidget,
    );
  });

  testWidgets('an applied plan ignores a tap on its options', (tester) async {
    await _show(tester, _card(applied: true));
    await tester.tap(find.byKey(const ValueKey<String>('day-plan-option-0')));
    await tester.pump();
    expect(_checkedIn(0), findsNothing);
    expect(find.byKey(const ValueKey<String>('day-plan-agree')), findsNothing);
  });
}
