// The family's living room (E26c): `zad_view_family_home` drawn as the server
// sent it — an adult's numbers, a child's without money, nothing when there is
// no answer — and it fits a 360×640 phone with large text.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/family/presentation/family_lounge_card.dart';
import 'package:zad/shared/budget/application/budget_controller.dart';
import 'package:zad/shared/worlds/application/world_views.dart';

import '../../support/fonts.dart';

final DateTime _now = DateTime.utc(2026, 12, 1, 12);

class _Budget extends BudgetController {
  @override
  BudgetView build() => const BudgetView();
}

Map<String, Object?> _num(num v) => <String, Object?>{
  'value': v,
  'source': 's',
};

final List<Object?> _members = <Object?>[
  <String, Object?>{
    'id': 'm1',
    'user_id': 'u1',
    'name': 'بابا',
    'last_seen_at': _now.toIso8601String(),
  },
  <String, Object?>{'id': 'm2', 'user_id': 'u2', 'name': 'يوسف عبد الرحمن'},
];

final Map<String, Object?> _adult = <String, Object?>{
  'ok': true,
  'view': 'family_home',
  'relation': 'adult',
  'numbers': <String, Object?>{
    'inventory_items': _num(1234),
    'medicines_visible': _num(3),
    'chores_open': _num(2),
    'adults': _num(2),
    'budget_total': _num(1250000),
  },
  'members': _members,
};

final Map<String, Object?> _minor = <String, Object?>{
  'ok': true,
  'view': 'family_home',
  'relation': 'minor',
  'numbers': <String, Object?>{'chores_open': _num(4)},
  'members': _members,
};

Finder _row(String key) => find.byKey(ValueKey<String>('lounge-$key'));

void main() {
  final tabs = <int>[];

  Future<void> pump(
    WidgetTester tester,
    Object? answer, {
    bool money = true,
  }) async {
    tabs.clear();
    await loadZadFonts();
    tester.view
      ..physicalSize = const Size(360, 640)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          nowProvider.overrideWithValue(() => _now),
          worldRpcProvider.overrideWithValue((fn, params) async => answer),
          budgetControllerProvider.overrideWith(_Budget.new),
        ],
        child: MaterialApp(
          theme: ZadTheme.light(),
          locale: const Locale('ar'),
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          builder: (context, app) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              disableAnimations: true,
              textScaler: const TextScaler.linear(1.3),
            ),
            child: app!,
          ),
          home: Scaffold(
            body: SingleChildScrollView(
              child: FamilyLoungeCard(showFinancials: money, onTab: tabs.add),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('an adult sees every number and who was seen', (tester) async {
    await pump(tester, _adult);
    expect(tester.takeException(), isNull);
    expect(find.text('بابا'), findsOneWidget);
    expect(find.text('متصل دلوقتي'), findsOneWidget);
    // A member with no sighting gets no dot and no line.
    expect(
      find.byKey(const ValueKey<String>('roster-presence-dot')),
      findsOneWidget,
    );
    expect(find.text('لسه ماظهرش'), findsNothing);
    expect(find.text('1,234'), findsOneWidget);
    expect(find.textContaining('1,250,000'), findsOneWidget);
    for (final key in <String>[
      'inventory_items',
      'medicines_visible',
      'chores_open',
      'adults',
      'budget_total',
    ]) {
      expect(_row(key), findsOneWidget);
    }

    await tester.ensureVisible(_row('chores_open'));
    await tester.tap(_row('chores_open'));
    await tester.ensureVisible(_row('adults'));
    await tester.tap(_row('adults'));
    expect(tabs, <int>[1, 2]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a child sees only what the server sent: no money', (
    tester,
  ) async {
    await pump(tester, _minor);
    expect(tester.takeException(), isNull);
    expect(_row('chores_open'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
    for (final key in <String>[
      'inventory_items',
      'medicines_visible',
      'adults',
      'budget_total',
    ]) {
      expect(_row(key), findsNothing);
    }
  });

  testWidgets('kids mode draws no budget', (tester) async {
    await pump(tester, _adult, money: false);
    expect(_row('budget_total'), findsNothing);
    expect(_row('chores_open'), findsOneWidget);
  });

  for (final (name, answer) in <(String, Object?)>[
    ('no answer', null),
    ('a refusal', <String, Object?>{'ok': false}),
  ]) {
    testWidgets('$name draws nothing', (tester) async {
      await pump(tester, answer);
      expect(find.byKey(const ValueKey<String>('family-lounge')), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
