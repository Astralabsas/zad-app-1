import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/intelligence/presentation/analysis/analysis_reports.dart';

import '../../../../support/quiet_household.dart';

class _Routes extends NavigatorObserver {
  final List<Route<dynamic>> pushed = <Route<dynamic>>[];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      pushed.add(route);
}

void main() {
  late ZadL10n l;
  late ZadLocalStore store;
  setUpAll(() async {
    tz_data.initializeTimeZones();
    l = await ZadL10n.delegate.load(const Locale('ar'));
  });

  setUp(() async {
    Hive.init('unused');
    Future<Box<String>> box(String name) =>
        Hive.openBox<String>(name, bytes: Uint8List(0));
    store = ZadLocalStore(
      outbox: await box('outbox'),
      transactions: await box('transactions'),
      documents: await box('documents'),
      chat: await box('chat'),
      inventory: await box('inventory'),
      shopping: await box('shopping'),
      pharmacy: await box('pharmacy'),
      subscriptions: await box('subscriptions'),
      device: await box('device'),
    );
  });

  tearDown(Hive.close);

  Future<_Routes> pump(WidgetTester tester) async {
    final routes = _Routes();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...quietHouseholdOverrides,
          localStoreProvider.overrideWithValue(store),
        ],
        child: MaterialApp(
          locale: const Locale('ar'),
          localizationsDelegates: ZadL10n.localizationsDelegates,
          supportedLocales: ZadL10n.supportedLocales,
          navigatorObservers: <NavigatorObserver>[routes],
          home: const Scaffold(
            body: SingleChildScrollView(child: AnalysisReports()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return routes;
  }

  // Each row opens its own report page; the observer sees the page pushed.
  for (final (name, title) in <(String, String Function(ZadL10n))>[
    ('the monthly report', (z) => z.anReportMonthly),
    ('the period report', (z) => z.anReportPeriod),
    ('the stress test', (z) => z.anReportStress),
    ('the AI report', (z) => z.anReportAi),
  ]) {
    testWidgets('$name row opens its page', (tester) async {
      final routes = await pump(tester);
      final before = routes.pushed.length;
      await tester.tap(find.text(title(l)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(routes.pushed.length, before + 1);
    });
  }
}
