// The father's household stock on Home: the card sits between the money and
// «عوالمك», draws what `zad_view_family_stock` sends, and draws nothing for a
// minor (`minor_no_access`). At 360x640 with text scale 1.3 it fits.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/home/presentation/home_screen.dart';
import 'package:zad/shared/budget/data/budget_repository.dart';
import 'package:zad/shared/budget/domain/budget_snapshot.dart';
import 'package:zad/shared/navigation/new_nav.dart';
import 'package:zad/shared/worlds/application/world_views.dart';

import '../../support/fonts.dart';
import '../../support/quiet_household.dart';

/// Refuses at once: a background refresh must not reach a Hive write while the
/// faked clock is in charge.
class _OfflineBudgetRemote implements BudgetRemote {
  @override
  Future<Map<String, dynamic>> fetch({
    required String userId,
    required String timeZone,
  }) => Future<Map<String, dynamic>>.error(const SocketException('offline'));
}

Map<String, dynamic> _budget() => <String, dynamic>{
  'user_id': 'user-1',
  'currency': 'ج.م',
  'timezone': 'Africa/Cairo',
  'spent': 3179.5,
  'income': 0,
  'committed': 1200,
  'days_left': 5,
  'cycle_length_days': 31,
  'threat': 'SAFE',
  'unverified_count': 0,
  'computed_at': '2026-09-19T12:00:00Z',
  'available': 3620.5,
  'remaining': 4820.5,
  'opening_balance': 8000,
  'limit_confirmed': true,
  'cycle_start': '2026-08-25',
  'cycle_end': '2026-09-25',
};

Map<String, Object?> _stock() => <String, Object?>{
  'ok': true,
  'view': 'family_stock',
  'items': 12,
  'low': 3,
  'out': 1,
  'expiring_7d': 2,
  'low_items': <Object?>[
    <String, Object?>{'name': 'رز', 'quantity': 1, 'owner_id': 'u1'},
  ],
  'members': <Object?>[
    <String, Object?>{'user_id': 'u1', 'is_me': true, 'items': 7, 'low': 2},
    <String, Object?>{'user_id': 'u2', 'is_me': false, 'items': 5, 'low': 1},
  ],
};

void main() {
  late Directory dir;
  late Box<String> documents;
  late Box<String> transactions;
  late Box<String> outboxBox;
  late Box<String> subsBox;
  final now = DateTime.parse('2026-12-02T12:00:00Z');

  setUpAll(() async {
    tz_data.initializeTimeZones();
    await loadZadFonts();
  });

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('zad_home_stock_test');
    Hive.init(dir.path);
    documents = await Hive.openBox<String>('documents');
    transactions = await Hive.openBox<String>('transactions');
    outboxBox = await Hive.openBox<String>('outbox');
    subsBox = await Hive.openBox<String>('subscriptions');
    await documents.put(
      'budget_state',
      jsonEncode(BudgetSnapshot.fromJson(_budget()).toJson()),
    );
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    await dir.delete(recursive: true);
  });

  Future<void> pumpHome(
    WidgetTester tester,
    Map<String, Object?> Function(String fn) answer,
  ) async {
    tester.view
      ..physicalSize = const Size(360, 640)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final overrides = <Override>[
      ...quietHouseholdOverrides,
      // Home's bank-access card reads the documents box (see home_screen_test).
      // The old layout's column.
      newNavEnabledProvider.overrideWithBuild((_, _) => false),
      localStoreProvider.overrideWithValue(
        ZadLocalStore(
          outbox: outboxBox,
          transactions: transactions,
          documents: documents,
          chat: documents,
          inventory: documents,
          shopping: documents,
          pharmacy: documents,
          subscriptions: subsBox,
          device: subsBox,
        ),
      ),
      nowProvider.overrideWithValue(() => now),
      worldRpcProvider.overrideWithValue((fn, p) async => answer(fn)),
      budgetRepositoryProvider.overrideWithValue(
        BudgetRepository(
          cache: documents,
          remote: _OfflineBudgetRemote(),
          signedInUserId: () => 'user-1',
        ),
      ),
    ];
    await tester.pumpWidget(
      ProviderScope(
        overrides: overrides,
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
          home: const Scaffold(body: HomeScreen()),
        ),
      ),
    );
    await tester.pump(Duration.zero);
    await tester.pump(const Duration(milliseconds: 400));
  }

  Map<String, Object?> answer(String fn, {required bool minor}) {
    if (fn == 'zad_view_family_stock') {
      return minor
          ? <String, Object?>{'ok': false, 'reason': 'minor_no_access'}
          : _stock();
    }
    return <String, Object?>{'ok': false};
  }

  testWidgets('home shows the household stock card for the father', (
    tester,
  ) async {
    await pumpHome(tester, (fn) => answer(fn, minor: false));
    final card = find.byKey(const ValueKey<String>('family-stock'));
    await tester.scrollUntilVisible(
      card,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(card, findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('home hides the stock card for a minor (minor_no_access)', (
    tester,
  ) async {
    await pumpHome(tester, (fn) => answer(fn, minor: true));
    expect(find.byKey(const ValueKey<String>('family-stock')), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
