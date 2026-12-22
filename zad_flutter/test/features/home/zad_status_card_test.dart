// «حالة زاد»: one green line when all works, open with the broken rows first
// otherwise. The screenshots run only with ZAD_SCREENS=1.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/home/presentation/zad_status_card.dart';
import 'package:zad/shared/alerts/data/alert_prefs.dart';
import 'package:zad/shared/bank/application/bank_access_controller.dart';
import 'package:zad/shared/bank/data/notification_drain.dart';
import 'package:zad/shared/calendar/calendar_sync.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/nearby/data/location_source.dart';
import 'package:zad_bank_listener/zad_bank_listener.dart';

import '../../support/fonts.dart';

final DateTime _now = DateTime.utc(2026, 11, 20, 12);

class _Bank extends BankAccessController {
  new(this.fixed);
  final BankAccessState fixed;

  @override
  BankAccessState build() => fixed;

  @override
  Future<void> refresh() async {}
}

class _Phone implements LocationSource {
  new(this.is_);
  LocationAccess is_;
  final List<String> calls = <String>[];

  @override
  Future<LocationAccess> access() async => is_;
  @override
  Future<LocationAccess> request() async {
    calls.add('request');
    return is_;
  }

  @override
  Future<Fix?> lastKnown() async => null;
  @override
  Future<Fix?> current() async => null;
  @override
  Future<void> openSettings() async => calls.add('settings');
  @override
  Future<void> openLocationSettings() async => calls.add('locationSettings');
}

final BankAccessState _flowing = BankAccessState(
  granted: true,
  pending: 0,
  lastConnectedAt: _now.subtract(const Duration(days: 1)),
  lastCapturedAt: _now.subtract(const Duration(hours: 1)),
  lastSeenAnyAt: _now.subtract(const Duration(minutes: 5)),
  checkedAt: _now,
);

final BankAccessState _stalled = BankAccessState(
  granted: true,
  pending: 0,
  lastConnectedAt: _now.subtract(const Duration(days: 5)),
  lastCapturedAt: _now.subtract(const Duration(days: 4)),
  lastSeenAnyAt: _now.subtract(const Duration(days: 2)),
  checkedAt: _now,
);

class _Calendar implements CalendarSync {
  bool on = false;
  int enabled = 0;

  @override
  bool get isOn => on;
  @override
  Future<bool> enable(BuildContext context) async {
    enabled++;
    on = true;
    return true;
  }

  @override
  Future<void> disable() async => on = false;
  @override
  Future<void> sync({bool force = false}) async {}
}

/// No listener plugin: its platform channel would never answer here, so every
/// call fails at once and the app-choice row is left out.
class _NoPlugin implements ZadBankListener {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Prefs implements AlertPrefs {
  @override
  bool isEnabled(String key) => false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _app({
  required BankAccessState bank,
  required _Phone phone,
  required bool battery,
  DateTime? snoozedAt,
}) => ProviderScope(
  overrides: [
    zadStatusSnoozedAtProvider.overrideWithValue(() => snoozedAt),
    nowProvider.overrideWithValue(() => _now),
    bankAccessControllerProvider.overrideWith(() => _Bank(bank)),
    locationSourceProvider.overrideWithValue(phone),
    batteryUnrestrictedProvider.overrideWithValue(() async => battery),
    bankListenerProvider.overrideWithValue(_NoPlugin()),
  ],
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ZadTheme.light(),
    locale: const Locale('ar'),
    supportedLocales: ZadL10n.supportedLocales,
    localizationsDelegates: ZadL10n.localizationsDelegates,
    home: Scaffold(
      backgroundColor: ZadColors.canvasTop,
      // Scrolls, as the card does on home.
      body: const SingleChildScrollView(
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 64, 20, 0),
          child: ZadStatusCard(),
        ),
      ),
    ),
  ),
);

void main() {
  late Future<bool> Function(WidgetRef) savedAllowed;
  late Future<bool> Function(WidgetRef) savedAsk;
  late Future<void> Function(WidgetRef) savedOpenNotifSettings;
  late bool notificationsOn;
  late int notifSettingsCalls;

  setUp(() {
    savedAllowed = ZadScreens.notificationsAllowed;
    savedAsk = ZadScreens.askNotifications;
    savedOpenNotifSettings = ZadScreens.openNotificationSettings;
    notificationsOn = true;
    notifSettingsCalls = 0;
    ZadScreens.notificationsAllowed = (_) async => notificationsOn;
    ZadScreens.askNotifications = (_) async => notificationsOn;
    ZadScreens.openNotificationSettings = (_) async {
      notifSettingsCalls++;
    };
  });
  tearDown(() {
    ZadScreens.notificationsAllowed = savedAllowed;
    ZadScreens.askNotifications = savedAsk;
    ZadScreens.openNotificationSettings = savedOpenNotifSettings;
  });

  Future<void> prepare(WidgetTester tester) async {
    await loadZadFonts();
    tester.view
      ..physicalSize = const Size(860, 1864)
      ..devicePixelRatio = 2;
    addTearDown(tester.view.reset);
  }

  Future<void> shoot(WidgetTester tester, String name) async {
    await tester.pumpAndSettle();
    await tester.pump();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../../../build/screens/zad_status_$name.png'),
    );
  }

  testWidgets('all working: one calm line, details on a tap', (tester) async {
    await tester.pumpWidget(
      _app(
        bank: _flowing,
        phone: _Phone(LocationAccess.granted),
        battery: true,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('زاد شغال وبيتابع'), findsOneWidget);
    expect(find.text('الإشعارات'), findsNothing);

    await tester.tap(find.text('زاد شغال وبيتابع'));
    await tester.pumpAndSettle();
    expect(find.text('الإشعارات'), findsOneWidget);
    expect(find.text('شغال'), findsWidgets);
    expect(find.byType(FilledButton), findsNothing);
  });

  testWidgets(
    'turning off notifications opens notification settings, not location',
    (tester) async {
      final phone = _Phone(LocationAccess.granted);
      await tester.pumpWidget(
        _app(
          bank: const BankAccessState(granted: false, pending: 0),
          phone: phone,
          battery: true,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('زاد شغال وبيتابع'));
      await tester.pumpAndSettle();
      // Battery cannot be turned off by the app, so only notifications and
      // location expose «اقفلها من الإعدادات».
      expect(find.text('اقفلها من الإعدادات'), findsNWidgets(2));
      await tester.ensureVisible(find.text('اقفلها من الإعدادات').first);
      await tester.tap(find.text('اقفلها من الإعدادات').first);
      await tester.pumpAndSettle();
      expect(notifSettingsCalls, 1);
      expect(phone.calls, isNot(contains('settings')));
    },
  );

  testWidgets('three broken: one line each, broken first, a button each', (
    tester,
  ) async {
    notificationsOn = false;
    final phone = _Phone(LocationAccess.serviceOff);
    await tester.pumpWidget(_app(bank: _stalled, phone: phone, battery: true));
    await tester.pumpAndSettle();

    expect(find.text('زاد شغال وبيتابع'), findsNothing);
    // Collapsed: one compact line per broken row, no detail text, no long
    // list (QA 2026-12-07: the card was ~3 screens tall).
    expect(find.byType(TextButton), findsNWidgets(3));
    expect(find.byType(FilledButton), findsNothing);
    expect(find.text('قراءة رسائل البنك'), findsOneWidget);
    expect(
      find.text('توفير البطارية'),
      findsNothing,
      reason: 'only what is broken, until the customer opens the card',
    );

    await tester.tap(find.text('شغّل الموقع'));
    await tester.pumpAndSettle();
    expect(phone.calls, contains('locationSettings'));
  });

  testWidgets('«مش دلوقتي» puts the location row away', (tester) async {
    await tester.pumpWidget(
      _app(bank: _flowing, phone: _Phone(LocationAccess.denied), battery: true),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('في حاجة محتاجة منك خطوة'));
    await tester.pumpAndSettle();
    expect(find.text('مش دلوقتي'), findsOneWidget);
    // Without a store the snooze cannot be saved (a test host): it stays.
  });

  testWidgets('snoozed: amber, honest line, not green, opens on a tap', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        bank: _flowing,
        phone: _Phone(LocationAccess.serviceOff),
        battery: true,
        snoozedAt: _now.subtract(const Duration(days: 1)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('زاد شغال وبيتابع'), findsNothing);
    expect(find.text('كله شغال ما عدا: الموقع'), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing, reason: 'not auto-open');

    await tester.tap(find.text('كله شغال ما عدا: الموقع'));
    await tester.pumpAndSettle();
    expect(find.text('شغّل الموقع'), findsOneWidget);
  });

  testWidgets('sleep learning: off is offered, asked for through the '
      'disclosure, and a child sees no switch', (tester) async {
    Widget app({required bool child}) => ProviderScope(
      overrides: [
        zadStatusSnoozedAtProvider.overrideWithValue(() => null),
        zadStatusChildProvider.overrideWithValue(child),
        nowProvider.overrideWithValue(() => _now),
        bankAccessControllerProvider.overrideWith(() => _Bank(_flowing)),
        locationSourceProvider.overrideWithValue(
          _Phone(LocationAccess.granted),
        ),
        batteryUnrestrictedProvider.overrideWithValue(() async => true),
        alertPrefsProvider.overrideWithValue(_Prefs()),
        bankListenerProvider.overrideWithValue(_NoPlugin()),
      ],
      child: MaterialApp(
        theme: ZadTheme.light(),
        locale: const Locale('ar'),
        supportedLocales: ZadL10n.supportedLocales,
        localizationsDelegates: ZadL10n.localizationsDelegates,
        home: const Scaffold(
          body: SingleChildScrollView(child: ZadStatusCard()),
        ),
      ),
    );

    await tester.pumpWidget(app(child: false));
    await tester.pumpAndSettle();
    await tester.tap(find.text('زاد شغال وبيتابع'));
    await tester.pumpAndSettle();
    expect(find.text('مش مفعّلة'), findsOneWidget);
    await tester.ensureVisible(find.text('شغّلها'));
    await tester.tap(find.text('شغّلها'));
    await tester.pumpAndSettle();
    expect(find.text('زاد يتعلّم مواعيد نومك؟'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(app(child: true));
    await tester.pumpAndSettle();
    await tester.tap(find.text('زاد شغال وبيتابع'));
    await tester.pumpAndSettle();
    expect(find.text('تعلّم مواعيد النوم'), findsNothing);
    expect(find.text('قراءة رسائل البنك'), findsNothing);
    expect(find.textContaining('اقفلها'), findsNothing);
  });

  testWidgets('calendar row: off is offered, turn on enables it', (
    tester,
  ) async {
    final cal = _Calendar();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          zadStatusSnoozedAtProvider.overrideWithValue(() => null),
          zadStatusChildProvider.overrideWithValue(false),
          nowProvider.overrideWithValue(() => _now),
          bankAccessControllerProvider.overrideWith(() => _Bank(_flowing)),
          locationSourceProvider.overrideWithValue(
            _Phone(LocationAccess.granted),
          ),
          batteryUnrestrictedProvider.overrideWithValue(() async => true),
          alertPrefsProvider.overrideWithValue(_Prefs()),
          bankListenerProvider.overrideWithValue(_NoPlugin()),
          calendarSyncProvider.overrideWithValue(cal),
        ],
        child: MaterialApp(
          theme: ZadTheme.light(),
          locale: const Locale('ar'),
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          home: const Scaffold(
            body: SingleChildScrollView(child: ZadStatusCard()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('زاد شغال وبيتابع'));
    await tester.pumpAndSettle();
    expect(find.text('مواعيد التقويم'), findsOneWidget);
    final turnOn = find.text('شغّلها').last;
    await tester.ensureVisible(turnOn);
    await tester.tap(turnOn);
    await tester.pumpAndSettle();
    expect(cal.enabled, 1);
  });

  testWidgets('screenshot: snoozed, collapsed amber', (tester) async {
    await prepare(tester);
    await tester.pumpWidget(
      _app(
        bank: _flowing,
        phone: _Phone(LocationAccess.serviceOff),
        battery: true,
        snoozedAt: _now.subtract(const Duration(days: 1)),
      ),
    );
    await shoot(tester, 'snoozed');
  }, skip: Platform.environment['ZAD_SCREENS'] != '1');

  testWidgets('screenshot: all working, collapsed', (tester) async {
    await prepare(tester);
    await tester.pumpWidget(
      _app(
        bank: _flowing,
        phone: _Phone(LocationAccess.granted),
        battery: true,
      ),
    );
    await tester.pumpAndSettle();
    await shoot(tester, 'working');
  }, skip: Platform.environment['ZAD_SCREENS'] != '1');

  testWidgets('screenshot: two broken, open', (tester) async {
    await prepare(tester);
    notificationsOn = true;
    await tester.pumpWidget(
      _app(
        bank: _stalled,
        phone: _Phone(LocationAccess.serviceOff),
        battery: true,
      ),
    );
    await tester.pumpAndSettle();
    await shoot(tester, 'broken');
  }, skip: Platform.environment['ZAD_SCREENS'] != '1');
}
