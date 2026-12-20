// The rescue plan card on Home: drawn only from a plan zad-brain's
// `rescue_plan` sends; a tap opens a payment's screen and writes nothing.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/home/data/rescue_plan_remote.dart';
import 'package:zad/features/home/presentation/home_screen.dart';
import 'package:zad/shared/budget/data/budget_repository.dart';
import 'package:zad/shared/budget/domain/budget_snapshot.dart';
import 'package:zad/shared/navigation/new_nav.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/worlds/application/world_views.dart';
import 'package:zad/shared/worlds/zad_world.dart';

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

Map<String, Object?> _answer() => <String, Object?>{
  'ok': true,
  'rescue_plan': <String, Object?>{
    'crisis': true,
    'suggestion_only': true,
    'payNow': <Object?>[
      <String, Object?>{'name': 'دوا', 'amount': 600, 'kind': 'medicine'},
    ],
    'defer': <Object?>[
      <String, Object?>{'name': 'نادي', 'amount': 700, 'kind': 'other'},
    ],
    'uncovered': <Object?>[
      <String, Object?>{'name': 'إيجار', 'amount': 9000, 'kind': 'rent'},
    ],
    'shortfall': 9000,
  },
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
    dir = await Directory.systemTemp.createTemp('zad_home_rescue_test');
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

  Future<void> pumpHome(WidgetTester tester, Object? answer) async {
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
      worldRpcProvider.overrideWithValue(
        (fn, p) async => <String, Object?>{'ok': false},
      ),
      rescuePlanProvider.overrideWith(
        (ref) async => RescuePlan.tryParse(answer),
      ),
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

  testWidgets('home shows the rescue plan, with nothing to press', (
    tester,
  ) async {
    await pumpHome(tester, _answer());
    final card = find.byKey(const ValueKey<String>('rescue-plan'));
    await tester.scrollUntilVisible(
      card,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(card, findsOneWidget);
    for (final name in <String>['دوا', 'نادي', 'إيجار']) {
      expect(
        find.descendant(of: card, matching: find.text(name)),
        findsOneWidget,
      );
    }
    expect(
      find.descendant(of: card, matching: find.byType(ButtonStyleButton)),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('a tap on a deferred payment opens it and moves no money', (
    tester,
  ) async {
    var opened = 0;
    final before = ZadScreens.worldScreen;
    addTearDown(() => ZadScreens.worldScreen = before);
    ZadScreens.worldScreen = (w) => w == ZadWorld.subs
        ? (_) async {
            opened++;
          }
        : null;
    await pumpHome(tester, _answer());
    final deferred = find.descendant(
      of: find.byKey(const ValueKey<String>('rescue-plan')),
      matching: find.text('نادي'),
    );
    await tester.scrollUntilVisible(
      deferred,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(deferred);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(deferred);
    await tester.pump();
    expect(opened, 1);
    expect(outboxBox.isEmpty, isTrue);
  });

  testWidgets('home draws no card without a plan', (tester) async {
    await pumpHome(tester, <String, Object?>{'ok': true, 'rescue_plan': null});
    expect(find.byKey(const ValueKey<String>('rescue-plan')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('the plan is asked from zad-brain as rescue_plan', () async {
    final bodies = <Object?>[];
    final client = SupabaseClient(
      'http://localhost',
      'anon',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((request) async {
        bodies.add(jsonDecode(request.body));
        expect(request.url.path, endsWith('/functions/v1/zad-brain'));
        return http.Response.bytes(
          utf8.encode(jsonEncode(_answer())),
          200,
          headers: <String, String>{'content-type': 'application/json'},
        );
      }),
    );
    final container = ProviderContainer(
      overrides: <Override>[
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
        supabaseClientProvider.overrideWithValue(client),
        budgetRepositoryProvider.overrideWithValue(
          BudgetRepository(
            cache: documents,
            remote: _OfflineBudgetRemote(),
            signedInUserId: () => 'user-1',
          ),
        ),
        nowProvider.overrideWithValue(() => now),
      ],
    );
    addTearDown(container.dispose);
    container.listen(rescuePlanProvider, (_, _) {});
    final plan = await container.read(rescuePlanProvider.future);
    expect(bodies, <Object?>[
      <String, Object?>{'action': 'rescue_plan'},
    ]);
    expect(plan?.shortfall, 9000);
    expect(plan?.payNow.single.name, 'دوا');
  });
}
