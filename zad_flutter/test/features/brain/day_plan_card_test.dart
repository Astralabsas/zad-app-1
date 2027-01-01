// The day plan card: options, reason and agree; locked shows the ad; applied
// has no agree.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/brain/data/day_plan_card_remote.dart';
import 'package:zad/features/brain/presentation/day_plan_card.dart';
import 'package:zad/features/home/presentation/occasion_card.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/brain/domain/occasion.dart'; import 'package:zad/shared/kids/
application/kids_mode_controller.dart';
import 'package:zad/shared/quota/presentation/ad_or_premium_actions.dart';

import '../../support/quiet_household.dart';

// Locked like the server sends it: conflicts only, no plan.
DayPlanCard _card({bool locked = false, bool applied = false}) => locked
    ? const DayPlanCard(
        day: '2027-01-01',
        conflicts: <String>['موعدين في نفس الساعة'],
        locked: true,
      )
    : DayPlanCard(
        day: '2027-01-01',
        conflicts: const <String>['موعدين في نفس الساعة'],
        locked: false,
        planKey: 'k',
        applied: applied,
        reason: 'أوفر وقت',
        options: const <DayPlanOption>[
          DayPlanOption(label: 'أ', recommended: false),
          DayPlanOption(label: 'ب', recommended: true, detail: '50 جنيه'),
        ],
      );

Future<void> _show(
  WidgetTester tester,
  DayPlanCard card, {
  Occasion? occasion,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...quietOrbOverrides,
        adsAllowedProvider.overrideWithValue(false),
        kidsModeActiveProvider.overrideWithValue(false),
        dayPlanCardProvider.overrideWith((ref) async => card),
        occasionTodayProvider.overrideWithValue(occasion),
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

void main() {
  testWidgets('occasion line shows only on an occasion day', (tester) async {
    const line = ValueKey<String>('day-plan-occasion');
    await _show(tester, _card());
    expect(find.byKey(line), findsNothing);
    await _show(
      tester,
      _card(),
      occasion: const Occasion(
        kind: OccasionKind.newYear,
        id: 'ny',
        title: 'سنة جديدة سعيدة',
        question: '',
        actionLabel: '',
        prompt: '',
      ),
    );
    expect(find.byKey(line), findsOneWidget);
    expect(find.text('سنة جديدة سعيدة'), findsOneWidget);
  });

  testWidgets('unlocked: options, reason and agree', (tester) async {
    await _show(tester, _card());
    expect(
      find.byKey(const ValueKey<String>('day-plan-option-1')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('day-plan-reason')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('day-plan-agree')),
      findsOneWidget,
    );
  });

  testWidgets('locked: conflicts and the ad, no agree', (tester) async {
    await _show(tester, _card(locked: true));
    expect(find.text('موعدين في نفس الساعة'), findsOneWidget);
    expect(find.byType(AdOrPremiumActions), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('day-plan-agree')), findsNothing);
  });

  test('apply answer: ok false with no error is a refusal', () {
    expect(
      dayPlanApplyResult(<String, dynamic>{
        'ok': false,
        'reply': 'مرفوض',
      }).error,
      'failed',
    );
    expect(
      dayPlanApplyResult(<String, dynamic>{'ok': false, 'error': 'locked'})
          .error,
      'locked',
    );
    expect(dayPlanApplyResult(<String, dynamic>{'ok': true}).error, isNull);
  });

  testWidgets('applied: no agree', (tester) async {
    await _show(tester, _card(applied: true));
    expect(
      find.byKey(const ValueKey<String>('day-plan-reason')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey<String>('day-plan-agree')), findsNothing);
  });
}
