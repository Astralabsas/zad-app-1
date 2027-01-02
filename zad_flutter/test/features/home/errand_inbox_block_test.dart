// The family request cards on Home: the buttons each role gets, the amount
// only where the house pays, and nothing at all on an empty inbox.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/home/presentation/errand_inbox_block.dart';
import 'package:zad/shared/budget/application/budget_controller.dart';
import 'package:zad/shared/errands/data/errand_inbox.dart';

class _MockClient extends Mock implements SupabaseClient;

class _MockFunctions extends Mock implements FunctionsClient;

class _Budget extends BudgetController {
  @override
  BudgetView build() => const BudgetView();

  @override
  Future<void> refresh({bool force = false}) async {}
}

class _Acts implements ErrandActions {
  final calls = <String>[];

  @override
  Future<String?> planAnswer(String id, {required bool done}) async {
    calls.add('plan $id $done');
    return result;
  }

  @override
  Future<String?> answer(String id, {required bool accept}) async {
    calls.add('answer $id $accept');
    return null;
  }

  String? result;

  @override
  Future<String?> unavailable(String id, {String? alt}) async {
    calls.add('unavailable $id $alt');
    return result;
  }

  @override
  Future<String?> altAnswer(String id, {required bool ok}) async {
    calls.add('alt $id $ok');
    return result;
  }

  @override
  Future<String?> approve(String id, {required bool ok}) async {
    calls.add('approve $id $ok');
    return null;
  }

  @override
  Future<String?> done(
    String id, {
    required bool fromHouse,
    required num amount,
    required String item,
    num? qty,
  }) async {
    calls.add('done $id $amount');
    return result;
  }
}

Future<_Acts> _pump(
  WidgetTester tester,
  List<Errand> list, {
  String? result,
}) async {
  final acts = _Acts()..result = result;
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        errandInboxProvider.overrideWith((ref) async => list),
        errandActionsProvider.overrideWithValue(acts),
        budgetControllerProvider.overrideWith(_Budget.new),
      ],
      child: const MaterialApp(
        localizationsDelegates: ZadL10n.localizationsDelegates,
        supportedLocales: ZadL10n.supportedLocales,
        locale: Locale('ar'),
        home: Scaffold(body: ErrandInboxBlock()),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return acts;
}

void main() {
  setUpAll(() => registerFallbackValue(HttpMethod.post));

  testWidgets('received pending: both buttons, accept calls answer(true)', (
    tester,
  ) async {
    final acts = await _pump(tester, const <Errand>[
      Errand(
        id: 'a',
        status: 'pending',
        role: 'received',
        text: 'لبن',
        fromAlias: 'ماما',
      ),
    ]);
    expect(find.byKey(const ValueKey('request-decline')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('request-accept')));
    await tester.pump();
    expect(acts.calls, <String>['answer a true']);
  });

  testWidgets('approve row shows the house amount and approves', (
    tester,
  ) async {
    final acts = await _pump(tester, const <Errand>[
      Errand(
        id: 'b',
        status: 'awaiting_approval',
        role: 'approve',
        text: 'لبن',
        item: 'لبن',
        qty: 2,
        houseAmount: 90,
        toAlias: 'علي',
      ),
    ]);
    expect(find.textContaining('90'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('request-accept')));
    await tester.pump();
    expect(acts.calls, <String>['approve b true']);
  });

  testWidgets('sent and paid from own shows no amount', (tester) async {
    await _pump(tester, const <Errand>[
      Errand(
        id: 'c',
        status: 'done',
        role: 'sent',
        text: 'لبن',
        paidFrom: 'own',
        toAlias: 'علي',
      ),
    ]);
    expect(find.text('اتجاب ✓'), findsOneWidget);
    expect(find.textContaining(RegExp(r'\d')), findsNothing);
  });

  testWidgets('empty inbox draws nothing', (tester) async {
    await _pump(tester, const <Errand>[]);
    expect(find.byKey(const ValueKey('request-card')), findsNothing);
  });

  testWidgets('requester sees the alternative with both buttons', (
    tester,
  ) async {
    final acts = await _pump(tester, const <Errand>[
      Errand(
        id: 'd',
        status: 'alt_proposed',
        role: 'sent',
        text: 'لبن',
        altItem: 'زبادي',
        toAlias: 'علي',
      ),
    ]);
    expect(find.text('لقى بدله: زبادي'), findsOneWidget);
    expect(find.text('ماشي'), findsOneWidget);
    expect(find.text('لأ'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('request-accept')));
    await tester.pump();
    expect(acts.calls, <String>['alt d true']);
  });

  testWidgets('not-found button only on accepted', (tester) async {
    await _pump(tester, const <Errand>[
      Errand(id: 'e', status: 'accepted', role: 'received', text: 'لبن'),
      Errand(id: 'f', status: 'alt_accepted', role: 'received', text: 'جبن'),
      Errand(id: 'g', status: 'accepted', role: 'sent', text: 'عيش'),
    ]);
    expect(find.byKey(const ValueKey('errand-unavailable')), findsOneWidget);
    expect(find.byKey(const ValueKey('errand-bought')), findsNWidgets(2));
  });

  testWidgets('unavailable sheet sends the alternative', (tester) async {
    final acts = await _pump(tester, const <Errand>[
      Errand(id: 'e', status: 'accepted', role: 'received', text: 'لبن'),
    ]);
    await tester.tap(find.byKey(const ValueKey('errand-unavailable')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('errand-alt')), 'زبادي');
    await tester.tap(find.byKey(const ValueKey('errand-unavailable-send')));
    await tester.pumpAndSettle();
    expect(acts.calls, <String>['unavailable e زبادي']);
  });

  for (final c in <(String, String)>[
    ('no_house_money_holder', 'مفيش حد مسؤول عن فلوس البيت، ادفع من جيبك'),
    ('not_accepted', 'الطلب مش في مرحلة تسمح بكده دلوقتي'),
  ]) {
    testWidgets('reason ${c.$1} shows its own message', (tester) async {
      await _pump(tester, const <Errand>[
        Errand(id: 'h', status: 'accepted', role: 'received', text: 'لبن'),
      ], result: c.$1);
      await tester.tap(find.byKey(const ValueKey('errand-bought')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('errand-amount')), '10');
      await tester.tap(find.byKey(const ValueKey('errand-house')));
      await tester.pumpAndSettle();
      expect(find.text(c.$2), findsOneWidget);
    });
  }

  testWidgets('amount 0 is blocked before the server', (tester) async {
    final acts = await _pump(tester, const <Errand>[
      Errand(id: 'h', status: 'accepted', role: 'received', text: 'لبن'),
    ]);
    await tester.tap(find.byKey(const ValueKey('errand-bought')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('errand-amount')), '0');
    await tester.tap(find.byKey(const ValueKey('errand-own')));
    await tester.pump();
    expect(find.byKey(const ValueKey('errand-error')), findsOneWidget);
    expect(acts.calls, isEmpty);
  });

  testWidgets('own agreed part: both buttons send the exact edge call', (
    tester,
  ) async {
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
    ).thenAnswer(
      (_) async => const FunctionResponse(data: {'ok': true}, status: 200),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          errandInboxProvider.overrideWith(
            (ref) async => const <Errand>[
              Errand(
                id: 'p1',
                status: 'done',
                role: 'received',
                text: 'العيش',
                confirmed: false,
              ),
            ],
          ),
          supabaseClientProvider.overrideWithValue(client),
          budgetControllerProvider.overrideWith(_Budget.new),
        ],
        child: const MaterialApp(
          localizationsDelegates: ZadL10n.localizationsDelegates,
          supportedLocales: ZadL10n.supportedLocales,
          locale: Locale('ar'),
          home: Scaffold(body: ErrandInboxBlock()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final key in <String>['errand-plan-done', 'errand-plan-cant']) {
      await tester.tap(find.byKey(ValueKey<String>(key)));
      await tester.pumpAndSettle();
    }
    final bodies = verify(
      () => functions.invoke(
        'zad-brain',
        body: captureAny(named: 'body'),
        headers: any(named: 'headers'),
        method: any(named: 'method'),
      ),
    ).captured;
    expect(bodies, <Map<String, dynamic>>[
      {'action': 'day_plan_answer', 'handoff_id': 'p1', 'answer': 'done'},
      {'action': 'day_plan_answer', 'handoff_id': 'p1', 'answer': 'cant'},
    ]);
  });

  for (final role in <String>['sent', 'received']) {
    testWidgets('agreed done part (done_at null) for $role shows waiting text '
        'and buttons only for the one who took it', (tester) async {
      await _pump(tester, <Errand>[
        Errand.fromJson(<String, dynamic>{
          'id': 'p1',
          'status': 'done',
          'role': role,
          'text': 'توصيل الأولاد',
          'from_alias': 'ماما',
          'to_alias': 'علي',
          'done_at': null,
        }),
      ]);
      expect(find.text('وافق، ومستنيين التأكيد'), findsOneWidget);
      expect(find.textContaining('اتجاب'), findsNothing);
      expect(
        find.byKey(const ValueKey('errand-plan-done')),
        role == 'received' ? findsOneWidget : findsNothing,
      );
    });
  }

  testWidgets('confirmed done part (done_at set) shows done text and no '
      'buttons', (tester) async {
    await _pump(tester, <Errand>[
      Errand.fromJson(const <String, dynamic>{
        'id': 'p2',
        'status': 'done',
        'role': 'sent',
        'text': 'لبن',
        'to_alias': 'علي',
        'done_at': '2026-12-27T10:00:00Z',
      }),
    ]);
    expect(find.text('اتجاب ✓'), findsOneWidget);
    expect(find.text('وافق، ومستنيين التأكيد'), findsNothing);
    expect(find.byType(FilledButton), findsNothing);
    expect(find.byType(OutlinedButton), findsNothing);
  });
}
