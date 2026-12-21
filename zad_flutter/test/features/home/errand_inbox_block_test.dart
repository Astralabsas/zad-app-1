// The family request cards on Home: the buttons each role gets, the amount
// only where the house pays, and nothing at all on an empty inbox.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/home/data/errand_inbox.dart';
import 'package:zad/features/home/presentation/errand_inbox_block.dart';

class _Acts implements ErrandActions {
  final calls = <String>[];

  @override
  Future<String?> answer(String id, {required bool accept}) async {
    calls.add('answer $id $accept');
    return null;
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
  }) async => null;
}

Future<_Acts> _pump(WidgetTester tester, List<Errand> list) async {
  final acts = _Acts();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        errandInboxProvider.overrideWith((ref) async => list),
        errandActionsProvider.overrideWithValue(acts),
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
}
