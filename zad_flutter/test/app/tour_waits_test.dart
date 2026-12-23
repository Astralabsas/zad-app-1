// The guided tour points at the house: it must not open over the budget gate
// (emulator run 51224510413), nor close a screen opened meanwhile.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:zad/app/shell/zad_tour.dart';
import 'package:zad/app/zad_shell.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/features/bank/presentation/app_choice_screen.dart';
import 'package:zad/features/budget/presentation/budget_gate_screen.dart';
import 'package:zad/features/home/presentation/essential_permissions.dart';

import '../support/shell_harness.dart';

void main() {
  final harness = ShellHarness();
  setUpAll(() async {
    tz_data.initializeTimeZones();
    await initializeDateFormatting('ar');
  });
  setUp(() async {
    await harness.open();
    await harness.deviceBox.put('tour_due', 'true');
    // The two questions before the tour, already answered.
    await harness.deviceBox.put(kPermissionsIntroKey, 'true');
    await harness.deviceBox.put(kAppChoiceAskedKey, 'true');
  });

  Future<void> pumpShell(WidgetTester tester) async {
    final container = harness.container('user-1');
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(theme: ZadTheme.light(), home: const ZadShell()),
      ),
    );
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  testWidgets('opens over the house, once', (tester) async {
    await pumpShell(tester);
    await settle(tester);
    expect(find.byType(ZadTourOverlay), findsOneWidget);
  });

  testWidgets('does not open over the budget gate', (tester) async {
    final state = jsonDecode(
      harness.documents.get('budget_state')!,
    ) as Map<String, dynamic>;
    await harness.documents.put(
      'budget_state',
      jsonEncode(<String, dynamic>{...state, 'limit_confirmed': false}),
    );
    await pumpShell(tester);
    await settle(tester);
    expect(find.byType(BudgetGateScreen), findsOneWidget);
    expect(find.byType(ZadTourOverlay), findsNothing);
  });

  testWidgets('waits for a screen the customer opened', (tester) async {
    await pumpShell(tester);
    final navigator = tester.state<NavigatorState>(find.byType(Navigator))
      ..push<void>(
        MaterialPageRoute<void>(builder: (_) => const Text('shared')),
      ).ignore();
    await settle(tester);
    expect(find.text('shared'), findsOneWidget);
    expect(find.byType(ZadTourOverlay), findsNothing);

    navigator.pop();
    await settle(tester);
    expect(find.byType(ZadTourOverlay), findsOneWidget);
  });
}
