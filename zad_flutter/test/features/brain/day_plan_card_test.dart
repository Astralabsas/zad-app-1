// The day plan card: options, reason and agree; locked shows the ad; applied
// has no agree.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/brain/data/day_plan_card_remote.dart';
import 'package:zad/features/brain/presentation/day_plan_card.dart';
import 'package:zad/features/home/presentation/occasion_card.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/brain/domain/occasion.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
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

class _MockClient extends Mock implements SupabaseClient;

class _MockFunctions extends Mock implements FunctionsClient;

/// Shows the card with the real provider and a fake zad-brain; returns every
/// body the card sent, in order.
Future<List<Map<String, dynamic>>> _showLive(
  WidgetTester tester, {
  String serverToday = '2027-01-01',
  Occasion? occasion,
}) async {
  final sent = <Map<String, dynamic>>[];
  final client = _MockClient();
  final functions = _MockFunctions();
  when(() => client.functions).thenReturn(functions);
  when(
    () => functions.invoke(
      any(),
      body: any(named: 'body'),
      headers: any(named: 'headers'),
      method: any(named: 'method'),
    ),
  ).thenAnswer((inv) async {
    final body = inv.namedArguments[#body] as Map<String, dynamic>;
    sent.add(body);
    if (body['action'] == 'day_plan_apply') {
      return const FunctionResponse(
        status: 200,
        data: <String, dynamic>{'ok': true, 'reply': 'تم'},
      );
    }
    // Echoes the day asked for, as the server does.
    return FunctionResponse(
      status: 200,
      data: <String, dynamic>{
        'ok': true,
        'day': body['day'] ?? serverToday,
        'conflicts': <String>['موعدين في نفس الساعة'],
        'plan': <String, dynamic>{
          'plan_key': 'k',
          'reason': 'أوفر وقت',
          'applied': false,
          'options': <Map<String, dynamic>>[
            <String, dynamic>{'label': 'أ', 'recommended': false},
            <String, dynamic>{'label': 'ب', 'recommended': true},
          ],
        },
      },
    );
  });
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...quietOrbOverrides,
        adsAllowedProvider.overrideWithValue(false),
        kidsModeActiveProvider.overrideWithValue(false),
        supabaseClientProvider.overrideWithValue(client),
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
  await _settle(tester);
  return sent;
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump();
  }
}

void main() {
  test('the day key keeps Latin digits whatever the app language', () {
    final before = Intl.defaultLocale;
    addTearDown(() => Intl.defaultLocale = before);
    Intl.defaultLocale = 'ar_EG';
    expect(dayPlanDayKey(DateTime(2027, 1, 2)), '2027-01-02');
    expect(dayPlanNextDay('2027-02-28'), '2027-03-01');
  });

  setUpAll(() => registerFallbackValue(HttpMethod.post));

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
      dayPlanApplyResult(<String, dynamic>{'ok': false, 'reply': 'مرفوض'})
          .error,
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

  testWidgets('today is the default read and sends the same body as before', (
    tester,
  ) async {
    final sent = await _showLive(tester);
    expect(sent, <Map<String, dynamic>>[
      <String, dynamic>{'action': 'day_plan_card'},
    ]);
    expect(find.text('موعدين في نفس الساعة'), findsOneWidget);
  });

  testWidgets('tomorrow re-reads for that day, and apply sends the same day', (
    tester,
  ) async {
    final sent = await _showLive(tester);
    const tomorrow = '2027-01-02';
    await tester.tap(find.text('بكره'));
    await _settle(tester);
    expect(sent.last, <String, dynamic>{
      'action': 'day_plan_card',
      'day': tomorrow,
    });
    await tester.tap(find.byKey(const ValueKey<String>('day-plan-agree')));
    await _settle(tester);
    expect(
      sent.where((b) => b['action'] == 'day_plan_apply'),
      <Map<String, dynamic>>[
        <String, dynamic>{
          'action': 'day_plan_apply',
          'day': tomorrow,
          'plan_key': 'k',
          'option_index': 2,
        },
      ],
    );
  });

  testWidgets('tomorrow shows its own title and hides the occasion line', (
    tester,
  ) async {
    const line = ValueKey<String>('day-plan-occasion');
    const occasion = Occasion(
      kind: OccasionKind.newYear,
      id: 'ny',
      title: 'سنة جديدة سعيدة',
      question: '',
      actionLabel: '',
      prompt: '',
    );
    await _showLive(tester, occasion: occasion);
    expect(find.text('خطة بكره'), findsNothing);
    expect(find.byKey(line), findsOneWidget);
    await tester.tap(find.text('بكره'));
    await _settle(tester);
    expect(find.text('خطة بكره'), findsOneWidget);
    expect(find.byKey(line), findsNothing);
  });

  testWidgets('tomorrow is the server today plus one day, across a month', (
    tester,
  ) async {
    final sent = await _showLive(tester, serverToday: '2027-01-31');
    await tester.tap(find.text('بكره'));
    await _settle(tester);
    expect(sent.last['day'], '2027-02-01');
  });

  testWidgets('tomorrow is the server today plus one day, across a year', (
    tester,
  ) async {
    final sent = await _showLive(tester, serverToday: '2027-12-31');
    await tester.tap(find.text('بكره'));
    await _settle(tester);
    expect(sent.last['day'], '2028-01-01');
  });
}
