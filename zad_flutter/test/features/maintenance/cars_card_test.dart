// The cars card: what is due is said from the server's answer (a km line names
// the customer's reading), and each action sends only what was typed.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/maintenance/presentation/cars_card.dart';

const List<Map<String, dynamic>> _cars = <Map<String, dynamic>>[
  <String, dynamic>{
    'id': 'c1',
    'name': 'كورولا',
    'odometer_km': 54700,
    'odometer_date': '2026-11-18',
    'tasks': <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 'oil1',
        'task': 'oil',
        'interval_km': 5000,
        'last_service_km': 50000,
        'due_km': 55000,
        'km_left': 300,
        'km_state': 'soon',
      },
      <String, dynamic>{
        'id': 'ins1',
        'task': 'insurance',
        'due_date': '2026-12-01',
        'date_state': 'soon',
      },
      <String, dynamic>{'id': 'bat1', 'task': 'battery'},
    ],
  },
  <String, dynamic>{'id': 'c2', 'name': 'النترا', 'tasks': <dynamic>[]},
];

void main() {
  late List<(String, Map<String, dynamic>)> writes;

  Future<void> open(WidgetTester tester) async {
    writes = <(String, Map<String, dynamic>)>[];
    tester.view
      ..physicalSize = const Size(860, 3600)
      ..devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: ZadTheme.light(),
        locale: const Locale('ar'),
        supportedLocales: ZadL10n.supportedLocales,
        localizationsDelegates: ZadL10n.localizationsDelegates,
        home: Scaffold(
          body: SingleChildScrollView(
            child: CarsCard(
              cars: _cars,
              todayIso: '2026-11-20',
              onWrite: (kind, payload) => writes.add((kind, payload)),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
  }

  Future<void> save(WidgetTester tester, List<String> values) async {
    await tester.pumpAndSettle();
    for (final (i, v) in values.indexed) {
      await tester.enterText(find.byType(TextField).at(i), v);
    }
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();
  }

  testWidgets('both cars, and unknown stays unknown', (tester) async {
    await open(tester);
    expect(find.text('كورولا'), findsOneWidget);
    expect(find.text('النترا'), findsOneWidget);
    expect(
      find.text(
        'فاضل 300 كم على 55000 كم، حسب آخر قراءة سجلتها (54700 كم)',
      ),
      findsOneWidget,
    );
    expect(find.text('ينتهي يوم 2026-12-01'), findsOneWidget);
    expect(find.text('لسه مش معروف، سجّل بياناته'), findsOneWidget);
    expect(find.text('العداد مش متسجل'), findsOneWidget);
  });

  testWidgets('a new item sends only what was typed', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const ValueKey<String>('add-oil-c2')));
    await save(tester, <String>['', '١٠٠٠٠', '', '']);
    expect(writes.single.$1, 'maintenance.added');
    expect(writes.single.$2, <String, dynamic>{
      'car_id': 'c2',
      'car_task': 'oil',
      'interval_km': 10000,
    });
  });

  testWidgets('done today without an odometer sends it as unknown', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.text('اتعملت النهاردة').first);
    await save(tester, <String>['']);
    expect(writes.single.$2, <String, dynamic>{
      'item_id': 'oil1',
      'patch': <String, dynamic>{
        'last_service_date': '2026-11-20',
        'last_service_km': null,
      },
    });
  });

  testWidgets('deleting a car asks first', (tester) async {
    await open(tester);
    await tester.tap(find.byTooltip('حذف العربية').first);
    await tester.pumpAndSettle();
    expect(writes, isEmpty);
    await tester.tap(find.widgetWithText(FilledButton, 'حذف'));
    await tester.pumpAndSettle();
    expect(writes.single.$2, <String, dynamic>{'item_id': 'c1'});
  });
}
