// Kotlin's NotificationCenterScreen: the unread count, opening one reads it,
// Kotlin's empty state, the bell's badge, and «تنبيهات ذكاء زاد» for the
// local insights.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/home/presentation/errand_inbox_block.dart';
import 'package:zad/features/notifications/presentation/notification_center_screen.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/errands/data/errand_inbox.dart';
import 'package:zad/shared/insights/application/insights_controller.dart';
import 'package:zad/shared/insights/application/local_insights.dart';
import 'package:zad/shared/insights/domain/insight.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';
import 'package:zad/shared/navigation/destinations.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/navigation/zad_slots.dart';
import 'package:zad/shared/notifications/application/notifications_controller.dart';
import 'package:zad/shared/notifications/domain/app_notification.dart';
import 'package:zad/shared/proposals/application/proposals_controller.dart';
import 'package:zad/shared/proposals/domain/transaction_proposal.dart';
import 'package:zad/shared/voice/application/zad_voice.dart';
import 'package:zad/shared/worlds/zad_world.dart';

import '../../support/fonts.dart';
import '../../support/quiet_household.dart';

class _Notifications extends NotificationsController {
  new(this.items);

  final List<AppNotification> items;
  final List<String> calls = <String>[];
  final List<bool> refreshes = <bool>[];

  @override
  NotificationsView build() => NotificationsView(items: items);

  @override
  Future<void> refresh({bool force = false}) async => refreshes.add(force);

  @override
  Future<void> markRead(AppNotification n) async => calls.add('read:${n.id}');

  @override
  Future<void> markAllRead() async => calls.add('all');
}

class _Insights extends InsightsController {
  @override
  InsightsView build() => const InsightsView(pending: <ZadInsight>[]);

  @override
  Future<void> refresh({bool force = false}) async {}
}

class _Proposals extends ProposalsController {
  new([this.rows = const <TransactionProposal>[]]);

  final List<TransactionProposal> rows;

  @override
  ProposalsView build() => ProposalsView(rows: rows);

  @override
  Future<void> refresh({bool force = false}) async {}
}

class _ErrandActs implements ErrandActions {
  final List<String> calls = <String>[];

  @override
  Future<String?> planAnswer(String id, {required bool done}) async => null;

  @override
  Future<String?> answer(String id, {required bool accept}) async {
    calls.add('answer:$id:$accept');
    return null;
  }

  @override
  Future<String?> altAnswer(String id, {required bool ok}) async => null;

  @override
  Future<String?> approve(String id, {required bool ok}) async => null;

  @override
  Future<String?> done(
    String id, {
    required bool fromHouse,
    required num amount,
    required String item,
    num? qty,
  }) async => null;

  @override
  Future<String?> unavailable(String id, {String? alt}) async => null;
}

class _FakeVoice implements ZadVoice {
  final List<String> spoken = <String>[];

  @override
  final ValueNotifier<bool> speaking = ValueNotifier<bool>(false);

  @override
  final ValueNotifier<double> level = ValueNotifier<double>(0);

  @override
  Future<void> speak(String text) async => spoken.add(text);

  @override
  void stop() {}
}

AppNotification _n(String id, {bool read = false, int hoursAgo = 1}) =>
    AppNotification(
      id: id,
      title: 'عنوان $id',
      message: 'رسالة $id',
      createdAt: DateTime.utc(
        2026,
        9,
        21,
        12,
      ).subtract(Duration(hours: hoursAgo)),
      isRead: read,
    );

void main() {
  late _Notifications fake;
  late _ErrandActs errandActs;
  late _FakeVoice voice;

  setUpAll(() async {
    tz_data.initializeTimeZones();
    await initializeDateFormatting('ar');
  });

  Future<void> pump(
    WidgetTester tester,
    List<AppNotification> items, {
    Widget child = const NotificationCenterScreen(),
    List<LocalInsight> local = const <LocalInsight>[],
    List<Errand> errands = const <Errand>[],
    List<TransactionProposal> proposals = const <TransactionProposal>[],
    bool isChild = false,
    bool kidsMode = false,
    void Function()? onErrandsRead,
  }) async {
    fake = _Notifications(items);
    errandActs = _ErrandActs();
    voice = _FakeVoice();
    ZadSlots.errandInboxBlock = () => const ErrandInboxBlock();
    ZadSlots.proposalCard = ({
      required proposal,
      required busy,
      required failed,
      required onDecide,
    }) => Text(proposal.title);
    tester.view
      ..physicalSize = const Size(430, 2600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...quietOrbOverrides,
          adsAllowedProvider.overrideWithValue(false),
          notificationsControllerProvider.overrideWith(() => fake),
          insightsControllerProvider.overrideWith(_Insights.new),
          proposalsControllerProvider.overrideWith(() => _Proposals(proposals)),
          alertInsightsProvider.overrideWithValue(local),
          isChildRoleProvider.overrideWithValue(isChild),
          kidsModeActiveProvider.overrideWithValue(kidsMode),
          errandInboxProvider.overrideWith((ref) async {
            onErrandsRead?.call();
            return errands;
          }),
          errandActionsProvider.overrideWithValue(errandActs),
          zadVoiceProvider.overrideWithValue(voice),
          nowProvider.overrideWithValue(() => DateTime.utc(2026, 9, 21, 12)),
          accountTimeZoneProvider.overrideWithValue('Africa/Cairo'),
        ],
        child: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: MaterialApp(
            theme: ZadTheme.light(),
            locale: const Locale('ar'),
            supportedLocales: ZadL10n.supportedLocales,
            localizationsDelegates: ZadL10n.localizationsDelegates,
            home: child is NotificationBell
                ? Scaffold(appBar: AppBar(actions: <Widget>[child]))
                : child,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  testWidgets("an empty list says so, in Kotlin's words", (tester) async {
    await pump(tester, <AppNotification>[]);
    expect(find.text('مفيش إشعارات دلوقتي.'), findsOneWidget);
    expect(find.text('هنعلمك أول ما يحصل حاجة تستاهل انتباهك'), findsOneWidget);
  });

  testWidgets('the unread count and «إشعارات التطبيق»', (tester) async {
    await pump(tester, <AppNotification>[_n('a'), _n('b', read: true)]);
    // The world's state line, and the two actions beside the list.
    expect(find.text('1 غير مقروء'), findsOneWidget);
    expect(find.text('الإشعارات'), findsWidgets);
    expect(find.text('علّم الكل مقروء'), findsOneWidget);
    expect(find.byTooltip('قراءة التنبيهات صوتيًا'), findsOneWidget);
  });

  testWidgets('notifications are grouped by day in the account zone', (
    tester,
  ) async {
    await pump(tester, <AppNotification>[
      // 2026-09-20 21:30 UTC is already the 21st in Cairo: still «اليوم».
      AppNotification(
        id: 'late',
        title: 'عنوان late',
        message: 'رسالة late',
        createdAt: DateTime.utc(2026, 9, 20, 21, 30),
        isRead: true,
      ),
      _n('old', hoursAgo: 30),
    ]);
    expect(find.text('اليوم'), findsOneWidget);
    expect(find.text('أمس'), findsOneWidget);
  });

  testWidgets('each notification wears its source world', (tester) async {
    await pump(tester, <AppNotification>[
      AppNotification(
        id: 'p',
        title: 'حان وقت جرعة الدواء',
        message: 'بنادول',
        createdAt: DateTime.utc(2026, 9, 21, 11),
      ),
    ]);
    final pill = ZadWorld.ph.label(
      tester.element(find.byType(NotificationCard)).l10n,
    );
    expect(
      find.descendant(
        of: find.byType(NotificationCard),
        matching: find.text(pill),
      ),
      findsOneWidget,
    );
  });

  testWidgets('«علّم الكل مقروء» marks everything read', (tester) async {
    await pump(tester, <AppNotification>[_n('a'), _n('b')]);
    await tester.tap(find.text('علّم الكل مقروء'));
    await tester.pump();
    expect(fake.calls, <String>['all']);
  });

  testWidgets('opening the center forces a read, so fresh alerts are written', (
    tester,
  ) async {
    await pump(tester, <AppNotification>[_n('a')]);
    expect(fake.refreshes, <bool>[true]);
  });

  testWidgets('opening one marks it read', (tester) async {
    await pump(tester, <AppNotification>[_n('a'), _n('b', read: true)]);
    await tester.tap(find.text('عنوان a'));
    await tester.pump();
    expect(fake.calls, <String>['read:a']);
  });

  testWidgets('a notification opens the page it is about, read or not', (
    tester,
  ) async {
    final opened = <HouseholdSection>[];
    ZadScreens.showHouseholdSection = (_, s) async => opened.add(s);
    await pump(tester, <AppNotification>[
      AppNotification(
        id: 'm',
        title: 'دواءك قرب يخلص',
        message: 'كونكور هيخلص بعد يوم',
        createdAt: DateTime.utc(2026, 9, 21, 11),
        isRead: true,
      ),
    ]);
    await tester.tap(find.text('دواءك قرب يخلص'));
    await tester.pump();
    expect(opened, <HouseholdSection>[HouseholdSection.pharmacy]);
  });

  testWidgets('local insights show under «تنبيهات ذكاء زاد»', (tester) async {
    await pump(
      tester,
      <AppNotification>[],
      local: const <LocalInsight>[
        LocalInsight(
          title: 'ميزانية البقالة على وشك النفاد',
          description: 'صرفت 900 من أصل 1000',
          type: 'Warning',
        ),
      ],
    );
    expect(find.text('تنبيهات ذكاء زاد'), findsOneWidget);
    expect(find.text('ميزانية البقالة على وشك النفاد'), findsOneWidget);
  });

  testWidgets('the bell counts unread', (tester) async {
    await pump(tester, <AppNotification>[
      for (var i = 0; i < 3; i++) _n('$i'),
      _n('r', read: true),
    ], child: const NotificationBell());
    expect(find.text('3'), findsOneWidget);
  });

  testWidgets('past a page, the bell says "99+" rather than a count', (
    tester,
  ) async {
    await pump(tester, <AppNotification>[
      for (var i = 0; i < 132; i++) _n('$i'),
    ], child: const NotificationBell());
    expect(find.text('99+'), findsOneWidget);
  });

  testWidgets('«حاجة خلصت» shows a button per item, never the raw link', (
    tester,
  ) async {
    const url =
        'https://www.amazon.eg/s?k=%D8%AD%D9%84%D9%8A%D8%A8&tag=zad04-21';
    await tester.pumpWidget(
      MaterialApp(
        theme: ZadTheme.light(),
        locale: const Locale('ar'),
        supportedLocales: ZadL10n.supportedLocales,
        localizationsDelegates: ZadL10n.localizationsDelegates,
        home: Scaffold(
          body: NotificationCard(
            title: '🛒 حليب خلص',
            message: 'حليب خلص عندك. جهزتلك لينك أمازون.\n• حليب: $url',
            source: ZadWorld.inv,
            isRead: false,
            onTap: () {},
          ),
        ),
      ),
    );
    expect(find.text('حليب خلص عندك. جهزتلك لينك أمازون.'), findsOneWidget);
    expect(find.text('حليب على أمازون'), findsOneWidget);
    expect(find.textContaining('https://'), findsNothing);
    expect(
      tester.getSize(find.byType(OutlinedButton)).height,
      greaterThanOrEqualTo(44),
    );
  });

  testWidgets('received pending errand shows with buttons, increments unread, '
      'hides empty', (tester) async {
    await pump(
      tester,
      <AppNotification>[],
      errands: const <Errand>[
        Errand(
          id: 'e1',
          status: 'pending',
          role: 'received',
          text: 'هات لبن وانت راجع',
          fromAlias: 'ماما',
        ),
      ],
    );
    expect(find.text('هات لبن وانت راجع'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('request-accept')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('request-decline')),
      findsOneWidget,
    );
    expect(find.text('1 غير مقروء'), findsOneWidget);
    expect(find.text('مفيش إشعارات دلوقتي.'), findsNothing);
  });

  testWidgets(
    'sent pending errand shows and hides empty without incrementing unread',
    (tester) async {
      await pump(
        tester,
        <AppNotification>[],
        errands: const <Errand>[
          Errand(
            id: 'e2',
            status: 'pending',
            role: 'sent',
            text: 'جيب عيش',
            toAlias: 'كريم',
          ),
        ],
      );
      expect(find.text('جيب عيش'), findsOneWidget);
      expect(find.text('كله مقروء'), findsOneWidget);
      expect(find.text('1 غير مقروء'), findsNothing);
      expect(find.text('مفيش إشعارات دلوقتي.'), findsNothing);
    },
  );

  testWidgets('pulling the page reads the family requests again', (
    tester,
  ) async {
    var reads = 0;
    await pump(tester, <AppNotification>[
      _n('a'),
    ], onErrandsRead: () => reads++);
    final opened = reads;
    expect(opened, greaterThan(0));
    await tester
        .widget<RefreshIndicator>(find.byType(RefreshIndicator))
        .onRefresh();
    await tester.pump();
    expect(reads, opened + 1);
  });

  testWidgets(
    'child account does not read or show errands and keeps empty state',
    (tester) async {
      var readCount = 0;
      await pump(
        tester,
        <AppNotification>[],
        isChild: true,
        onErrandsRead: () => readCount++,
        errands: const <Errand>[
          Errand(
            id: 'e1',
            status: 'pending',
            role: 'received',
            text: 'هات لبن وانت راجع',
            fromAlias: 'ماما',
          ),
        ],
      );
      expect(readCount, 0);
      expect(find.text('هات لبن وانت راجع'), findsNothing);
      expect(find.text('مفيش إشعارات دلوقتي.'), findsOneWidget);
    },
  );

  testWidgets('accepting an errand from notifications calls answer(true)', (
    tester,
  ) async {
    await pump(
      tester,
      <AppNotification>[],
      errands: const <Errand>[
        Errand(
          id: 'e1',
          status: 'pending',
          role: 'received',
          text: 'هات لبن',
          fromAlias: 'ماما',
        ),
      ],
    );
    await tester.tap(find.byKey(const ValueKey<String>('request-accept')));
    await tester.pump();
    expect(errandActs.calls, <String>['answer:e1:true']);
  });

  testWidgets('family errands section appears above bank proposals section', (
    tester,
  ) async {
    await pump(
      tester,
      <AppNotification>[],
      errands: const <Errand>[
        Errand(
          id: 'e1',
          status: 'pending',
          role: 'received',
          text: 'هات لبن',
          fromAlias: 'ماما',
        ),
      ],
      proposals: <TransactionProposal>[
        TransactionProposal(
          id: 'p1',
          amount: 150,
          title: 'سوبرماركت النور',
          status: ProposalStatus.awaitingConfirmation,
          createdAt: DateTime.utc(2026, 9, 21, 10),
          expiresAt: DateTime.utc(2026, 9, 28, 10),
        ),
      ],
    );
    final familyY = tester.getTopLeft(find.text('العيلة')).dy;
    final bankY = tester.getTopLeft(find.text('عمليات بنكية بانتظارك')).dy;
    expect(familyY, lessThan(bankY));
  });

  testWidgets('read aloud speaks waiting errands before other alerts', (
    tester,
  ) async {
    await pump(
      tester,
      <AppNotification>[],
      errands: const <Errand>[
        Errand(
          id: 'e1',
          status: 'pending',
          role: 'received',
          text: 'هات لبن',
          fromAlias: 'ماما',
        ),
      ],
    );
    await tester.tap(find.byTooltip('قراءة التنبيهات صوتيًا'));
    await tester.pump();
    expect(voice.spoken, <String>['ماما. هات لبن']);
  });

  testWidgets('screenshot: the notifications world', (tester) async {
    await loadZadFonts();
    AppNotification at(
      String id,
      String title,
      String msg,
      int h, {
      bool read = true,
    }) => AppNotification(
      id: id,
      title: title,
      message: msg,
      createdAt: DateTime.utc(2026, 9, 21, 12).subtract(Duration(hours: h)),
      isRead: read,
    );
    await pump(tester, <AppNotification>[
      at(
        '1',
        'حان وقت جرعة الدواء',
        'كونكور ٥ مجم — جرعة الصبح',
        2,
        read: false,
      ),
      at(
        '2',
        '⚠️ تنبيه الميزانية — 85%',
        'صرفت 8,500 من ميزانيتك',
        3,
        read: false,
      ),
      at('3', '📦 مخزون منخفض', 'اللبن والأرز نزلوا في قائمة التسوق', 5),
      at('4', '🔔 تجديد نتفليكس قريب!', 'خلال 3 أيام بمبلغ 120 جنيه', 28),
      at('5', 'نصيحة من زاد', 'جرّب قائمة التسوق الذكية', 30),
    ]);
    tester.view
      ..physicalSize = const Size(860, 1864)
      ..devicePixelRatio = 2;
    await tester.pump(const Duration(milliseconds: 600));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../../../build/screens/world_notif.png'),
    );
  }, skip: Platform.environment['ZAD_SCREENS'] != '1');
}
