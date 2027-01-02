// The claim this screen makes is that the figure is on screen in the first
// frame. This holds it to that: one pump, no settle, no awaiting the network.
//
// Everything that touches the disk happens in setUp, never in a test body.
// `testWidgets` runs its body against a faked clock and a real Hive write
// inside it does not progress — the test hangs rather than fails, which costs
// far more to diagnose than it does to avoid. The remote here refuses
// immediately for the same reason: a refresh that succeeded would write to the
// cache mid-body. What a *successful* refresh does is covered next door in
// budget_controller_test.dart, which is a plain test() with a real event loop.

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/data/sync/outbox.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/zad_look.dart';
import 'package:zad/core/design/zad_look_setting.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/features/home/domain/day_phase.dart';
import 'package:zad/features/home/presentation/home_glance_card.dart';
import 'package:zad/features/home/presentation/home_screen.dart';
import 'package:zad/features/home/presentation/home_today_card.dart';
import 'package:zad/features/home/presentation/interactive_house_map.dart';
import 'package:zad/features/home/presentation/today_page.dart';
import 'package:zad/features/home/presentation/zad_status_card.dart';
import 'package:zad/features/settings/presentation/monthly_limit_sheet.dart';
import 'package:zad/features/transactions/presentation/quick_expense_sheet.dart';
import 'package:zad/shared/ads/presentation/native_ad.dart';
import 'package:zad/shared/budget/application/budget_controller.dart';
import 'package:zad/shared/budget/data/budget_repository.dart';
import 'package:zad/shared/budget/domain/budget_snapshot.dart';
import 'package:zad/shared/companion/application/go_bubble.dart';
import 'package:zad/shared/home_mode/home_mode.dart';
import 'package:zad/shared/insights/data/insights_repository.dart';
import 'package:zad/shared/inventory/application/pantry_controller.dart';
import 'package:zad/shared/inventory/application/shopping_controller.dart';
import 'package:zad/shared/inventory/domain/inventory_item.dart';
import 'package:zad/shared/inventory/domain/shopping_item.dart';
import 'package:zad/shared/inventory/domain/shortage.dart';
import 'package:zad/shared/navigation/zad_slots.dart';
import 'package:zad/shared/notifications/data/notifications_remote.dart';
import 'package:zad/shared/notifications/data/notifications_repository.dart';
import 'package:zad/shared/pharmacy/application/pharmacy_controller.dart';
import 'package:zad/shared/pharmacy/domain/dose_slot.dart';
import 'package:zad/shared/pharmacy/domain/dose_time.dart';
import 'package:zad/shared/pharmacy/domain/medicine.dart';
import 'package:zad/shared/settings/data/settings_repository.dart';
import 'package:zad/shared/subscriptions/data/subscriptions_remote.dart';
import 'package:zad/shared/subscriptions/data/subscriptions_repository.dart';
import 'package:zad/shared/transactions/data/transactions_remote.dart';
import 'package:zad/shared/transactions/data/transactions_repository.dart';
import 'package:zad/shared/worlds/application/world_views.dart';
import 'package:zad/shared/worlds/domain/family_roster.dart';
import 'package:zad/shared/worlds/presentation/roster_avatar.dart';

import '../../support/quiet_household.dart';

/// Refuses at once, so the screen's background refresh never writes to disk
/// while the faked clock is in charge.
class _OfflineRemote implements BudgetRemote {
  int calls = 0;

  @override
  Future<Map<String, dynamic>> fetch({
    required String userId,
    required String timeZone,
  }) {
    calls++;
    return Future<Map<String, dynamic>>.error(const SocketException('offline'));
  }
}

/// The settings row, without a server. The home screen reaches it the moment
/// the "set a budget" sheet opens, and the controller behind that sheet reads
/// `zad_users` as it builds.
///
/// It refuses immediately, for the same reason [_OfflineRemote] does: a read
/// that succeeded would write to the cache while the faked clock is in charge,
/// and a Hive write there never completes — the test hangs rather than fails.
/// This one did hang, before the refusal was added.
class _FakeSettingsRemote implements SettingsRemote {
  @override
  Future<Map<String, dynamic>?> fetch({required String userId}) =>
      Future<Map<String, dynamic>?>.error(const SocketException('offline'));

  @override
  Future<Map<String, dynamic>?> upsertReturning(Map<String, dynamic> sent) =>
      Future<Map<String, dynamic>?>.error(const SocketException('offline'));
}

class _FakeTransactionsRemote implements TransactionsRemote {
  @override
  Future<Map<String, dynamic>?> updateReturning(
    Map<String, dynamic> patch,
  ) async => null;

  @override
  Future<void> delete(String id) async {}

  @override
  Future<bool> exists(String id) async => false;

  @override
  Future<List<Map<String, dynamic>>> fetchPeriod({
    required String userId,
    required DateTime startsAt,
    required DateTime endsAt,
  }) async => <Map<String, dynamic>>[];

  @override
  Future<Map<String, dynamic>?> upsertReturning(
    Map<String, dynamic> row,
  ) async => row;
}

Map<String, dynamic> _state() => <String, dynamic>{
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

/// The same account before it has told us anything: the server answers with
/// nulls, not zeroes, for an unconfirmed limit.
Map<String, dynamic> _stateWithNoBudget() => <String, dynamic>{
  ..._state(),
  'available': null,
  'remaining': null,
  'opening_balance': null,
  'limit_confirmed': false,
  'threat': 'UNKNOWN',
};

/// Refuses at once: a widget test must not let a background refresh reach a
/// Hive write, which never completes under the fake clock.
class _OfflineSubscriptions implements SubscriptionsRemote {
  @override
  Future<List<Map<String, dynamic>>> fetchAll({required String userId}) =>
      Future<List<Map<String, dynamic>>>.error(
        const SocketException('offline'),
      );

  @override
  Future<Map<String, dynamic>?> upsertReturning(Map<String, dynamic> row) =>
      Future<Map<String, dynamic>?>.error(const SocketException('offline'));

  @override
  Future<void> remove(String id) =>
      Future<void>.error(const SocketException('offline'));
}

/// Insights with no server: every call refuses at once, so Home's section
/// renders from the (empty) cache and a background refresh cannot write.
class _OfflineInsights implements InsightsRemote {
  @override
  Future<List<Map<String, dynamic>>> fetchPending(String userId) =>
      Future<List<Map<String, dynamic>>>.error(
        const SocketException('offline'),
      );

  @override
  Future<void> setStatus(String id, String status, {String? reason}) =>
      Future<void>.error(const SocketException('offline'));

  @override
  Future<String?> statusOf(String id) =>
      Future<String?>.error(const SocketException('offline'));

  @override
  Future<DateTime?> markSeen(String id, DateTime at) =>
      Future<DateTime?>.error(const SocketException('offline'));

  @override
  Future<void> remember({
    required String userId,
    required String scope,
    required String note,
    required double confidence,
  }) => Future<void>.error(const SocketException('offline'));
}

/// Refuses at once, for the same reason as the subscriptions stand-in.
class _OfflineNotifications implements NotificationsRemote {
  @override
  Future<List<Map<String, dynamic>>> fetchLatest({
    required String userId,
    required int limit,
  }) => Future<List<Map<String, dynamic>>>.error(
    const SocketException('offline'),
  );

  @override
  Future<Map<String, dynamic>?> markReadReturning(String id) =>
      Future<Map<String, dynamic>?>.error(const SocketException('offline'));

  @override
  Future<void> markAllRead({required String userId, required DateTime upTo}) =>
      Future<void>.error(const SocketException('offline'));

  @override
  Future<int> unreadUpTo({required String userId, required DateTime upTo}) =>
      Future<int>.error(const SocketException('offline'));
}

class _MilkToBuy extends QuietShopping {
  @override
  ShoppingView build() => const ShoppingView(
    items: <ShoppingItem>[ShoppingItem(id: 's', userId: 'u', itemName: 'لبن')],
  );
}

void main() {
  late Directory dir;
  late Box<String> documents;
  late Box<String> transactions;
  late Box<String> outboxBox;
  late Box<String> subsBox;
  late _OfflineRemote remote;

  final now = DateTime.parse('2026-09-19T12:00:00Z');

  setUpAll(() async {
    tz_data.initializeTimeZones();
    await initializeDateFormatting('ar');
  });

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('zad_home_test');
    Hive.init(dir.path);
    documents = await Hive.openBox<String>('documents');
    transactions = await Hive.openBox<String>('transactions');
    outboxBox = await Hive.openBox<String>('outbox');
    subsBox = await Hive.openBox<String>('subscriptions');
    remote = _OfflineRemote();

    await documents.put(
      'budget_state',
      jsonEncode(BudgetSnapshot.fromJson(_state()).toJson()),
    );
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    await dir.delete(recursive: true);
  });

  ProviderContainer containerWith({
    DateTime? at,
    List<Override>? household,
    List<Override> extra = const <Override>[],
  }) {
    late TransactionsRepository txns;
    final outbox = Outbox(
      box: outboxBox,
      send: (entry) => txns.sendQueued(entry),
      clock: () => now,
    );
    txns = TransactionsRepository(
      cache: transactions,
      remote: _FakeTransactionsRemote(),
      outbox: () => outbox,
      newId: () => 'txn',
      signedInUserId: () => 'user-1',
    );

    return ProviderContainer(
      overrides: [
        ...(household ?? quietHouseholdOverrides),
        // The home screen now carries the bank-access card, which reads the
        // documents box. A screen test that leaves it out is not testing the
        // app — localStoreProvider throws by design rather than opening boxes
        // lazily, so the omission surfaces here rather than on a device.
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
        nowProvider.overrideWithValue(() => at ?? now),
        transactionsRepositoryProvider.overrideWithValue(txns),
        insightsRepositoryProvider.overrideWithValue(
          InsightsRepository(
            cache: documents,
            remote: _OfflineInsights(),
            outbox: () => outbox,
            signedInUserId: () => 'user-1',
          ),
        ),
        notificationsRepositoryProvider.overrideWithValue(
          NotificationsRepository(
            cache: documents,
            remote: _OfflineNotifications(),
            outbox: () => outbox,
            signedInUserId: () => 'user-1',
          ),
        ),
        subscriptionsRepositoryProvider.overrideWithValue(
          SubscriptionsRepository(
            cache: subsBox,
            remote: _OfflineSubscriptions(),
            outbox: () => outbox,
            newId: () => 'sub',
            signedInUserId: () => 'user-1',
          ),
        ),
        settingsRepositoryProvider.overrideWithValue(
          SettingsRepository(
            cache: documents,
            remote: _FakeSettingsRemote(),
            outbox: () => outbox,
            signedInUserId: () => 'user-1',
            now: () => now,
          ),
        ),
        budgetRepositoryProvider.overrideWithValue(
          BudgetRepository(
            cache: documents,
            remote: remote,
            signedInUserId: () => 'user-1',
          ),
        ),
        ...extra,
      ],
    );
  }

  // Home's list is lazy: a tall window builds all of it.
  Future<void> pumpHome(
    WidgetTester tester,
    ProviderContainer container, {
    double height = 2400,
  }) async {
    await tester.binding.setSurfaceSize(Size(412, height));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: ZadTheme.light(),
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(body: HomeScreen()),
          ),
        ),
      ),
    );
    // Every block enters through ZadAppearOnEntry, which draws from a timer
    // of at most 105ms (Kotlin's per-block delays) — frames, not a network
    // round trip.
    await tester.pump(Duration.zero);
    await tester.pump(const Duration(milliseconds: 120));
  }

  // The money card's amount: «≈» until this session has heard the server.
  Finder money(String amount) => find.descendant(
    of: find.byKey(const ValueKey<String>('figure-money')),
    matching: find.textContaining(amount, findRichText: true),
  );
  Finder page(String id) => find.byKey(ValueKey<String>('page-$id'));

  testWidgets('camera, voice and expense are docked at the thumb, in sight '
      'before and after a scroll', (tester) async {
    final container = containerWith();
    addTearDown(container.dispose);
    var voice = 0;
    var camera = 0;
    await tester.binding.setSurfaceSize(const Size(412, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: ZadTheme.light(),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: HomeScreen(
                onOpenVoice: () => voice++,
                onOpenCamera: () => camera++,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));
    for (var i = 0; i < 2; i++) {
      for (final id in <String>['camera', 'voice', 'add']) {
        expect(tester.getRect(page(id)).bottom, inInclusiveRange(820, 900));
      }
      await tester.drag(
        find.byKey(const PageStorageKey<String>('today')),
        const Offset(0, -700),
      );
      await tester.pump(const Duration(milliseconds: 600));
    }
    await tester.tap(page('voice'));
    await tester.tap(page('camera'));
    expect((voice, camera), (1, 1));
    // Let the reaction timers finish.
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('a failing ranking leaves Today as it was', (tester) async {
    final container = containerWith(
      extra: <Override>[
        todayViewProvider.overrideWith((ref) async => throw StateError('x')),
      ],
    );
    addTearDown(container.dispose);
    await pumpHome(tester, container);

    expect(find.byType(TodayPage), findsOneWidget);
    expect(find.byType(HomeMoneyCard), findsOneWidget);
    // The recipe slot stands on its own triggers; only the ranking is empty.
    expect(tester.widget<TodayRanked>(find.byType(TodayRanked)).cards, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('bank operations waiting for a yes show on the page, '
      'on the page itself', (tester) async {
    final proposals = ZadSlots.homeProposalsSection;
    ZadSlots.homeProposalsSection = () =>
        const SizedBox(key: ValueKey<String>('proposals'), height: 20);
    addTearDown(() => ZadSlots.homeProposalsSection = proposals);
    final container = containerWith();
    addTearDown(container.dispose);

    await pumpHome(tester, container);

    expect(find.byKey(const ValueKey<String>('proposals')), findsOneWidget);
  });

  testWidgets('the cached figure is on screen in the first frame', (
    tester,
  ) async {
    final container = containerWith();
    addTearDown(container.dispose);

    // One pump. No pumpAndSettle, no awaiting anything — and the remote is
    // offline, so nothing on screen can have come from the network.
    await pumpHome(tester, container);

    // What is free to spend, marked «≈»: the offline refresh never confirmed
    // it. Present either way, never waited for, never counted up from zero.
    expect(money('≈ 4,821'), findsOneWidget);
  });

  testWidgets('the ad sits apart from the buttons that earn attempts', (
    tester,
  ) async {
    final container = containerWith();
    addTearDown(container.dispose);

    await pumpHome(tester, container, height: 6000);
    await tester.pump(const Duration(milliseconds: 800));

    final rewards = find.byKey(const ValueKey<String>('rewards-card'));
    expect(rewards, findsOneWidget);
    // The cards between them can be empty, so a finger never slips.
    expect(
      tester.getTopLeft(find.byType(ZadNativeAd)).dy -
          tester.getBottomLeft(rewards).dy,
      greaterThanOrEqualTo(56),
    );
  });

  const me = RosterMember(
    id: 'f1',
    userId: 'user-1',
    name: 'أنا',
    isMe: true,
    kind: 'adult',
    role: 'admin',
  );
  final mum = RosterMember(
    id: 'f2',
    userId: 'user-2',
    name: 'ماما',
    isMe: false,
    kind: 'adult',
    role: 'member',
    lastSeenAt: now.subtract(const Duration(seconds: 30)),
  );

  testWidgets('the page in order: the house, the money, all sections, the day, '
      'the family, shopping', (tester) async {
    const milk = InventoryItem(
      id: '1',
      userId: 'u',
      itemName: 'لبن',
      quantity: 0,
    );
    final container = containerWith(
      household: [
        pantryControllerProvider.overrideWith(
          () => QuietPantry(
            const PantryView(
              items: <InventoryItem>[milk],
              shortages: <Shortage>[
                Shortage(item: milk, reason: ShortageReason.outOfStock),
              ],
            ),
          ),
        ),
        // What ran out is on the list: «النهارده» reads it from there.
        shoppingControllerProvider.overrideWith(_MilkToBuy.new),
        pharmacyControllerProvider.overrideWith(QuietPharmacy.new),
        ...quietHouseholdOverrides.skip(3),
      ],
      extra: [
        familyRosterProvider.overrideWith(
          (ref) async => FamilyRoster(<RosterMember>[me, mum]),
        ),
      ],
    );
    addTearDown(container.dispose);

    await pumpHome(tester, container, height: 6000);
    await tester.pump(const Duration(milliseconds: 50));

    // The blocks, in this order from the top.
    final order = <Finder>[
      find.byType(InteractiveHouseMap),
      find.byType(HomeMoneyCard),
      find.byKey(const ValueKey<String>('today-all-sections')),
      find.byType(HomeTodayCard),
      find.byKey(const ValueKey<String>('home-family-strip')),
      find.byKey(const ValueKey<String>('home-shop')),
    ];
    for (final f in order) {
      expect(f, findsOneWidget);
    }
    for (var i = 1; i < order.length; i++) {
      expect(
        tester.getTopLeft(order[i]).dy,
        greaterThan(tester.getTopLeft(order[i - 1]).dy),
      );
    }
    expect(find.text('ماما'), findsOneWidget);
    // Both of them: the one holding the phone is online too.
    expect(find.text('متصل دلوقتي'), findsNWidgets(2));
    // The same faces as the family tab, and the status is never cut off.
    final strip = find.byKey(const ValueKey<String>('home-family-strip'));
    // Counted in the strip: the house's sofa shows the same faces.
    expect(
      find.descendant(of: strip, matching: find.byType(RosterAvatar)),
      findsNWidgets(2),
    );
    for (final t in tester.widgetList<Text>(
      find.descendant(of: strip, matching: find.byType(Text)),
    )) {
      if (t.data!.startsWith('آخر ظهور')) expect(t.maxLines, isNull);
    }
    // What works on this phone keeps its line, whatever else asks.
    expect(find.byType(ZadStatusCard), findsOneWidget);
  });

  for (final (label, seen, said) in <(String, Duration?, String)>[
    ('nobody else seen', null, '1 متصل دلوقتي'),
    ('both online', const Duration(seconds: 30), '2 متصل دلوقتي'),
  ]) {
    testWidgets('the sofa counts the one holding the phone: $label', (
      tester,
    ) async {
      final other = RosterMember(
        id: 'f2',
        userId: 'user-2',
        name: 'ماما',
        isMe: false,
        kind: 'adult',
        role: 'member',
        lastSeenAt: seen == null ? null : now.subtract(seen),
      );
      final container = containerWith(
        extra: [
          familyRosterProvider.overrideWith(
            (ref) async => FamilyRoster(<RosterMember>[me, other]),
          ),
        ],
      );
      addTearDown(container.dispose);

      await pumpHome(tester, container);
      await tester.pump(const Duration(milliseconds: 50));

      final map = find.byType(InteractiveHouseMap);
      expect(
        find.descendant(of: map, matching: find.textContaining(said)),
        findsWidgets,
      );
      expect(
        find.descendant(of: map, matching: find.text('مفيش حد متصل')),
        findsNothing,
      );
    });
  }

  testWidgets('no family: the strip draws nothing', (tester) async {
    final container = containerWith(
      extra: [
        familyRosterProvider.overrideWith(
          (ref) async => const FamilyRoster(<RosterMember>[me]),
        ),
      ],
    );
    addTearDown(container.dispose);

    await pumpHome(tester, container);
    await tester.pump(const Duration(milliseconds: 50));

    expect(
      find.byKey(const ValueKey<String>('home-family-strip')),
      findsNothing,
    );
    expect(find.byType(HomeMoneyCard), findsOneWidget);
  });

  testWidgets('the greeting follows the account zone; a calm day says so', (
    tester,
  ) async {
    final container = containerWith();
    addTearDown(container.dispose);

    await pumpHome(tester, container);
    // 12:00 UTC is 15:00 in the account's zone (Cairo). No name yet: the
    // greeting drops «يا ...» altogether.
    expect(find.text('نهارك سعيد'), findsOneWidget);
    expect(find.textContaining('يا ...'), findsNothing);
    // Nothing short, no dose, no renewal: the card says so.
    expect(find.text('النهارده في بيتك'), findsOneWidget);
    expect(find.text('مفيش نواقص ولا جرعات ولا تجديدات قريبة'), findsOneWidget);
  });

  testWidgets('23:00 in Cairo is night, whatever the device says', (
    tester,
  ) async {
    final container = containerWith(at: DateTime.parse('2026-09-19T20:00:00Z'));
    addTearDown(container.dispose);

    await pumpHome(tester, container);

    expect(find.text('ليلة هادية'), findsOneWidget);
  });

  test('the hours fall into the five skies', () {
    expect(homeDayPhaseOf(5), HomeDayPhase.dawn);
    expect(homeDayPhaseOf(9), HomeDayPhase.morning);
    expect(homeDayPhaseOf(13), HomeDayPhase.noon);
    expect(homeDayPhaseOf(17), HomeDayPhase.evening);
    expect(homeDayPhaseOf(23), HomeDayPhase.night);
    expect(homeDayPhaseOf(3), HomeDayPhase.night);
  });

  testWidgets(
    'the docked «+» opens the quick expense sheet, send held till valid',
    (tester) async {
      final container = containerWith();
      addTearDown(container.dispose);

      await pumpHome(tester, container);
      await tester.tap(page('add'));
      // An autofocused field: pumpAndSettle would wait on the cursor forever.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(QuickExpenseSheet), findsOneWidget);
      FilledButton send() => tester.widget<FilledButton>(
        find.ancestor(
          of: find.text('إرسال'),
          matching: find.byWidgetPredicate((w) => w is FilledButton),
        ),
      );
      expect(send().onPressed, isNull, reason: 'nothing typed yet');

      await tester.enterText(find.byType(TextField).at(1), '0');
      await tester.pump();
      expect(send().onPressed, isNull, reason: 'a zero is not an expense');

      await tester.enterText(find.byType(TextField).at(1), '75');
      await tester.pump();
      expect(send().onPressed, isNull, reason: 'an amount with no name');

      await tester.enterText(find.byType(TextField).at(0), 'حلاقة');
      await tester.pump();
      expect(send().onPressed, isNotNull);
    },
  );

  testWidgets('a failing refresh marks the figure without hiding it', (
    tester,
  ) async {
    final container = containerWith();
    addTearDown(container.dispose);

    await pumpHome(tester, container);
    await tester.pump();

    expect(remote.calls, 1, reason: 'the screen never asked the server');
    // The number is still there. A failed refresh is a reason to say it is not
    // confirmed, never a reason to replace it with an error.
    expect(money('≈ 4,821'), findsOneWidget);
    expect(container.read(budgetControllerProvider).isStale, isTrue);
  });

  group('with nothing cached', () {
    // A nested setUp, not a flag set in the test body: the shared setUp has
    // already run by the time a body starts, and clearing the box from inside
    // one would be a disk write against the faked clock.
    setUp(() => documents.delete('budget_state'));

    testWidgets('shows a state, never a blank screen', (tester) async {
      final container = containerWith();
      addTearDown(container.dispose);

      await pumpHome(tester, container);

      // The house, the day and the way in are all there; the money says it
      // does not know, never a zero.
      expect(find.byType(InteractiveHouseMap), findsOneWidget);
      expect(money('—'), findsOneWidget);
    });
  });

  group('with no confirmed limit', () {
    // The cache is rewritten here rather than in the test body. A Hive write
    // inside `testWidgets` runs against the faked clock and never completes —
    // the suite hangs instead of failing, which is the trap this file's header
    // warns about and which this group walked straight into once.
    setUp(() async {
      await documents.put(
        'budget_state',
        jsonEncode(BudgetSnapshot.fromJson(_stateWithNoBudget()).toJson()),
      );
    });

    testWidgets('tapping the empty money card opens the sheet that sets a '
        'budget', (tester) async {
      final container = containerWith();
      addTearDown(container.dispose);

      await pumpHome(tester, container);
      expect(money('—'), findsOneWidget);
      await tester.tap(money('—'));
      // Pumped past the sheet's entrance rather than settled: its autofocused
      // field blinks forever.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(MonthlyLimitSheet), findsOneWidget);
      expect(find.text('تعديل الرصيد'), findsWidgets);
    });
  });

  testWidgets('every money figure on home carries its currency', (
    tester,
  ) async {
    final container = containerWith();
    addTearDown(container.dispose);

    await pumpHome(tester, container);
    expect(money('3,179.5 ج.م'), findsOneWidget);
    expect(money('1,200 ج.م'), findsOneWidget);
    // The house's office: never «4.8 ألف».
    expect(
      find.descendant(
        of: find.byKey(const ValueKey<String>('house-plate-office')),
        matching: find.text('4,820.5 ج.م'),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey<String>('budget-edit')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final sheet = find.byType(MonthlyLimitSheet);
    expect(find.textContaining('· 3,179.5 ج.م'), findsOneWidget);
    // The currency keeps a gap from the typed figure.
    final field = find.descendant(
      of: sheet,
      matching: find.byType(EditableText),
    );
    final suffix = find.descendant(of: sheet, matching: find.text('ج.م'));
    // Either side: the sheet's direction is the app's.
    final typed = tester.getRect(field);
    final sign = tester.getRect(suffix);
    expect(
      math.max(typed.left - sign.right, sign.left - typed.right),
      greaterThanOrEqualTo(ZadSpacing.sm),
    );
  });

  testWidgets('the pencil on the money card changes the budget', (
    tester,
  ) async {
    final container = containerWith();
    addTearDown(container.dispose);

    await pumpHome(tester, container);
    await tester.tap(find.byKey(const ValueKey<String>('budget-edit')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(MonthlyLimitSheet), findsOneWidget);
  });

  testWidgets('home offers no sign-out', (tester) async {
    final container = containerWith();
    addTearDown(container.dispose);

    await pumpHome(tester, container);

    // Sign-out lives inside settings, beside the warning about unsent
    // writes. One tap from the balance to "log out" put the most destructive
    // action on this screen next to the least destructive one.
    expect(find.byTooltip('اخرج من الحساب'), findsNothing);
    expect(find.textContaining('تسجيل الخروج'), findsNothing);
  });

  for (final mode in HomeMode.values) {
    testWidgets('«شكل زاد» ${mode.name} builds home', (tester) async {
      final container = containerWith(
        extra: <Override>[
          homeModeProvider.overrideWith(() => _FixedMode(mode)),
        ],
      );
      addTearDown(container.dispose);
      await pumpHome(tester, container);
      expect(tester.takeException(), isNull);
      final tiles = find.byKey(const ValueKey<String>('simple-action'));
      if (mode == HomeMode.simple) {
        expect(
          find.byKey(const ValueKey<String>('simple-home-card')),
          findsOne,
        );
        expect(tiles.evaluate().length, lessThanOrEqualTo(4));
        expect(tiles, findsWidgets);
        expect(find.byType(TodayPage), findsNothing);
      } else {
        expect(tiles, findsNothing);
        expect(find.byType(HomeMoneyCard), findsOneWidget);
      }
    });
  }

  testWidgets('what is due leads and is not repeated below; one number each '
      'for shopping and doses', (tester) async {
    const pill = Medicine(
      id: 'm',
      userId: 'u',
      name: 'بنادول',
      doseTimesRaw: '09:00',
      dailyDoseCount: 1,
      remainingQuantity: 20,
    );
    final container = containerWith(
      household: <Override>[
        ...quietHouseholdOverrides.take(1),
        pharmacyControllerProvider.overrideWith(
          () => QuietPharmacy(
            PharmacyView(
              today: <DoseSlot>[
                DoseSlot(
                  medicine: pill,
                  time: const DoseTime(12, 0),
                  scheduledAt: now,
                ),
              ],
            ),
          ),
        ),
        shoppingControllerProvider.overrideWith(_MilkToBuy.new),
        ...quietHouseholdOverrides.skip(3),
      ],
      // The living look says it in the house's rooms instead.
      extra: <Override>[zadLookProvider.overrideWith(_LuxeLook.new)],
    );
    addTearDown(container.dispose);
    await pumpHome(tester, container);

    expect(
      find.byKey(const ValueKey<String>('home-mode-switcher')),
      findsNothing,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey<String>('home-now')),
        matching: find.text('بنادول'),
      ),
      findsOneWidget,
    );
    expect(find.text('بنادول'), findsOneWidget);
    String figure(String id) => tester
        .widget<Text>(
          find
              .descendant(
                of: find.byKey(ValueKey<String>('figure-$id')),
                matching: find.byType(Text),
              )
              .first,
        )
        .data!;
    expect(money('4,821'), findsOneWidget);
    expect(figure('shopping'), '1');
    expect(figure('doses'), '1');
    expect(tester.takeException(), isNull);
    // Let Zado's timers finish.
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('«البسيط» is one tap away from the full page', (tester) async {
    final container = containerWith(
      extra: <Override>[
        homeModeProvider.overrideWith(() => _FixedMode(HomeMode.simple)),
        homeModeSuggestedProvider.overrideWith(_MemSuggested.new),
      ],
    );
    addTearDown(container.dispose);
    await pumpHome(tester, container);

    expect(find.byKey(const ValueKey<String>('simple-home-card')), findsOne);
    await tester.tap(
      find.byKey(const ValueKey<String>('home-mode-pill-current')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(container.read(homeModeProvider), HomeMode.current);
    expect(find.byType(TodayPage), findsOneWidget);
  });

  testWidgets('HomeMode.simple picks top 4 most-opened sections and shows '
      'HomeGlanceCard for parent', (tester) async {
    final container = containerWith(
      extra: <Override>[
        homeModeProvider.overrideWith(() => _FixedMode(HomeMode.simple)),
        homeIsParentProvider.overrideWithValue(true),
        screenOpensProvider.overrideWith(
          () => _FixedOpens(const <String, int>{
            'prices': 15,
            'offers': 12,
            'games': 9,
            'tasbiha': 6,
          }),
        ),
      ],
    );
    addTearDown(container.dispose);
    await pumpHome(tester, container);

    expect(find.byType(HomeGlanceCard), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('home-glance')), findsOneWidget);

    final actionTexts = tester
        .widgetList<Text>(
          find.descendant(
            of: find.byKey(const ValueKey<String>('simple-home-card')),
            matching: find.byType(Text),
          ),
        )
        .map((t) => t.data)
        .whereType<String>()
        .toList();
    expect(actionTexts, contains('أسعار النهارده'));
    expect(actionTexts, contains('عروضي'));
    expect(actionTexts, contains('ألعاب زادو'));
    expect(actionTexts, contains('بستان التسبيح'));
  });
}

class _FixedMode extends HomeModeController {
  new(this.mode);
  final HomeMode mode;

  @override
  HomeMode build() => mode;

  @override
  void set(HomeMode mode) => state = mode;
}

class _MemSuggested extends HomeModeSuggested {
  @override
  bool build() => false;

  @override
  void done() => state = true;
}

class _FixedOpens extends ScreenOpensController {
  new(this.opens);
  final Map<String, int> opens;

  @override
  Map<String, int> build() => opens;
}

class _LuxeLook extends ZadLookController {
  @override
  ZadLook build() => ZadLook.luxe;
}
