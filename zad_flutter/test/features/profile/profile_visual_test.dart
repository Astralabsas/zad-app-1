// E25, batch B3: pictures at the head of حسابي's sub-screens, the reads and
// the terms, and for their dialogs, loading, empty and error states — on a
// 360x640 phone with large text and reduced motion: no overflow, nothing left
// moving. The terms' words stay as they were.

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/components/zad_art_loading.dart';
import 'package:zad/core/design/components/zad_empty_state.dart';
import 'package:zad/core/design/components/zad_sheet_hero.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/auth/presentation/sign_out_action.dart';
import 'package:zad/features/notification_reads/data/notification_reads_repository.dart';
import 'package:zad/features/notification_reads/presentation/notification_reads_screens.dart';
import 'package:zad/features/profile/data/automation_diagnostics_remote.dart';
import 'package:zad/features/profile/data/consumption_pattern_remote.dart';
import 'package:zad/features/profile/domain/automation_diagnosis.dart';
import 'package:zad/features/profile/domain/consumption_pattern.dart';
import 'package:zad/features/profile/presentation/automation_diagnostics_screen.dart';
import 'package:zad/features/profile/presentation/consumption_pattern_screen.dart';
import 'package:zad/features/profile/presentation/profile_sub_screens.dart';
import 'package:zad/features/support/presentation/terms_screen.dart';
import 'package:zad/shared/auth/application/session_controller.dart';
import 'package:zad/shared/bank/application/bank_access_controller.dart';
import 'package:zad/shared/bank/data/bank_rejected_log.dart';
import 'package:zad/shared/bank/domain/bank_notification.dart';
import 'package:zad/shared/budget/application/budget_controller.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/data/family_repository.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';
import 'package:zad/shared/settings/application/settings_controller.dart';
import 'package:zad/shared/support/support_tools.dart';

import '../../support/fonts.dart';
import '../../support/quiet_household.dart';

const Family _family = Family(
  id: 'f1',
  inviteCode: 'ZAD-1A2B3C4D5E',
  members: <FamilyMember>[
    FamilyMember(id: 'm1', userId: 'me', role: FamilyRole.admin, alias: 'بابا'),
    FamilyMember(
      id: 'm2',
      userId: 'yousef',
      role: FamilyRole.child,
      alias: 'يوسف عبد الرحمن محمد عبد العزيز',
    ),
  ],
);

class _Family extends FamilyController {
  new(this.view);

  final FamilyView view;

  @override
  FamilyView build() => view;

  @override
  Future<void> refresh() async {}
}

class _Settings extends SettingsController {
  @override
  SettingsView build() => const SettingsView();
}

class _RecordingSettings extends SettingsController {
  final List<double> saved = <double>[];

  @override
  SettingsView build() => const SettingsView();

  @override
  Future<bool> setMonthlyLimit(double limit) async {
    saved.add(limit);
    return true;
  }
}

class _Budget extends BudgetController {
  @override
  BudgetView build() => const BudgetView();
}

class _Bank extends BankAccessController {
  @override
  BankAccessState build() => BankAccessState(
    granted: true,
    pending: 0,
    lastConnectedAt: DateTime.utc(2026, 11, 30, 9),
    lastSeenAnyAt: DateTime.utc(2026, 11, 30, 10),
  );

  @override
  Future<void> refresh() async {}
}

class _Session extends SessionController {
  @override
  String? build() => 'me';

  @override
  int get pendingWriteCount => 3;
}

class _Diagnostics implements AutomationDiagnosticsRemote {
  new(this.answer);

  final Future<ServerAutomation> Function() answer;

  @override
  Future<ServerAutomation> read(DateTime now) => answer();
}

class _Reads implements NotificationReadsRepository {
  new(this.answer);

  final Future<List<NotificationRead>> Function() answer;

  @override
  Future<Map<ReadKind, bool>> switches() async => <ReadKind, bool>{};

  @override
  Future<void> setSwitch(ReadKind kind, {required bool enabled}) async {}

  @override
  Future<List<NotificationRead>> readsSince(DateTime since) => answer();
}

final ConsumptionPattern _pattern = consumptionPatternFromJson(
  <String, dynamic>{
    'avg_weekly_spending': 1250000.4,
    'favorite_stores': <Object?>[
      <String, dynamic>{
        'store': 'هايبر ماركت أولاد رجب فرع المعادي الجديدة',
        'visits': 16,
        'share': 41,
      },
    ],
    'shopping_rhythm': <String, dynamic>{
      'top_weekday': 5,
      'top_part': 'evening',
      'typical_gap_days': 4,
      'shopping_days': 9,
    },
    'item_cycles': <Object?>[
      <String, dynamic>{
        'item': 'زيت عباد الشمس الكبير',
        'cycle_days': 14,
        'set_by_customer': true,
        'due_in_days': 9,
        'due': false,
      },
    ],
  },
)!;

void main() {
  late Directory dir;
  late ZadLocalStore store;

  setUpAll(tz_data.initializeTimeZones);

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('zad_profile_visual');
    Hive.init(dir.path);
    store = await ZadLocalStore.open();
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    await dir.delete(recursive: true);
  });

  Future<void> pump(
    WidgetTester tester,
    Widget home, {
    List<Override> extra = const <Override>[],
    Size size = const Size(360, 640),
  }) async {
    await loadZadFonts();
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          ...quietOrbOverrides,
          supabaseClientProvider.overrideWithValue(quietSupabase),
          localStoreProvider.overrideWithValue(store),
          nowProvider.overrideWithValue(() => DateTime.utc(2026, 11, 30, 12)),
          accountCountryProvider.overrideWithValue('EG'),
          accountTimeZoneProvider.overrideWithValue('Africa/Cairo'),
          settingsControllerProvider.overrideWith(_Settings.new),
          budgetControllerProvider.overrideWith(_Budget.new),
          bankAccessControllerProvider.overrideWith(_Bank.new),
          sessionControllerProvider.overrideWith(_Session.new),
          ...extra,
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
          home: home,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> scrollThrough(WidgetTester tester) async {
    expect(tester.takeException(), isNull);
    for (var i = 0; i < 12; i++) {
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -400));
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull);
    }
    // A scroll bar or an overscroll may still be settling.
    await tester.pump(const Duration(seconds: 2));
    expect(tester.hasRunningAnimations, isFalse);
  }

  Override family(FamilyView view) =>
      familyControllerProvider.overrideWith(() => _Family(view));

  for (final (name, view) in <(String, FamilyView)>[
    (
      'with a family',
      const FamilyView(status: InFamily(_family), userId: 'me'),
    ),
    ('without one', const FamilyView(status: NoFamily(), userId: 'me')),
  ]) {
    testWidgets('family management $name', (tester) async {
      await pump(
        tester,
        const FamilyManagementScreen(),
        extra: <Override>[family(view)],
      );
      expect(find.byType(ZadHeroArt), findsOneWidget);
      await scrollThrough(tester);
    });
  }

  testWidgets('payment and budget, and the parser test dialog', (tester) async {
    await tester.runAsync(
      () => BankRejectedLog(store.documents).add(
        'com.example.a.very.long.bank.package.name.wallet',
        BankRejectReason.unparsed,
        'رسالة طويلة من البنك محدش فهمها ' * 4,
      ),
    );
    await pump(tester, const PaymentAndBudgetScreen());
    expect(find.byType(ZadHeroArt), findsOneWidget);
    final button = find.widgetWithText(FilledButton, 'اختبار');
    await tester.scrollUntilVisible(
      button,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('تمام'));
    await tester.pumpAndSettle();
    await scrollThrough(tester);
  });

  testWidgets('payment budget validates input and accepts Arabic digits', (
    tester,
  ) async {
    final settings = _RecordingSettings();
    await pump(
      tester,
      const PaymentAndBudgetScreen(),
      extra: <Override>[
        settingsControllerProvider.overrideWith(() => settings),
      ],
    );
    await tester.tap(find.byTooltip('Edit Budget'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '0');
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();
    expect(settings.saved, isEmpty);
    expect(find.text('المبلغ لازم يكون رقم موجب'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);

    await tester.enterText(find.byType(TextField), '٥٠٠٠');
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();
    expect(settings.saved, <double>[5000]);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('a customer sees the bank state, not the parser test', (
    tester,
  ) async {
    await tester.runAsync(
      () => BankRejectedLog(store.documents)
          .add('com.example.bank', BankRejectReason.unparsed, 'رسالة من البنك'),
    );
    await pump(
      tester,
      const PaymentAndBudgetScreen(),
      extra: <Override>[supportToolsProvider.overrideWithValue(false)],
    );
    await tester.scrollUntilVisible(
      find.text('لسه ما اتقرتش أي عملية'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('اختبار', skipOffstage: false), findsNothing);
    expect(
      find.text('آخر الرسائل اللي اترفضت', skipOffstage: false),
      findsNothing,
    );
    expect(
      find.textContaining('قراءة إشعارات البنك:', skipOffstage: false),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('assistant alerts', (tester) async {
    await pump(tester, const AssistantAlertsScreen());
    expect(find.byType(ZadHeroArt), findsOneWidget);
    await scrollThrough(tester);
  });

  final diagnostics = <String, ServerAutomation>{
    'failed': const ServerAutomation(
      ingest: null,
      moments: null,
      telegramLinked: null,
      pushTokens: null,
    ),
    'empty': const ServerAutomation(
      ingest: <IngestRow>[],
      moments: <MomentRow>[],
      telegramLinked: false,
      pushTokens: 0,
    ),
    'full': ServerAutomation(
      ingest: <IngestRow>[
        IngestRow(
          at: DateTime(2026, 11, 30, 10),
          status: 'ignored',
          title: 'البنك الأهلي المصري — خدمة العملاء',
        ),
      ],
      moments: <MomentRow>[
        MomentRow(
          at: DateTime(2026, 11, 30, 8),
          moment: 'morning_greeting',
          status: 'sent',
        ),
      ],
      telegramLinked: true,
      pushTokens: 2,
    ),
  };

  for (final MapEntry(key: name, value: server) in diagnostics.entries) {
    testWidgets('diagnostics $name', (tester) async {
      await pump(
        tester,
        const AutomationDiagnosticsScreen(),
        extra: <Override>[
          automationDiagnosticsRemoteProvider.overrideWithValue(
            _Diagnostics(() async => server),
          ),
        ],
      );
      await scrollThrough(tester);
    });
  }

  testWidgets('diagnostics while loading shows a picture', (tester) async {
    final never = Completer<ServerAutomation>();
    await pump(
      tester,
      const AutomationDiagnosticsScreen(),
      extra: <Override>[
        automationDiagnosticsRemoteProvider.overrideWithValue(
          _Diagnostics(() => never.future),
        ),
      ],
    );
    await tester.scrollUntilVisible(
      find.byType(ZadArtLoading),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await scrollThrough(tester);
  });

  final patterns = <String, Future<ConsumptionPattern?> Function()>{
    'loading': () => Completer<ConsumptionPattern?>().future,
    'learning': () async => null,
    'failed': () async => throw StateError('offline'),
    'full': () async => _pattern,
  };

  for (final MapEntry(key: name, value: read) in patterns.entries) {
    testWidgets('consumption pattern $name', (tester) async {
      await pump(
        tester,
        const ConsumptionPatternScreen(),
        extra: <Override>[
          consumptionPatternProvider.overrideWith((ref) => read()),
        ],
      );
      expect(find.byType(ZadHeroArt), findsOneWidget);
      expect(
        find.byType(ZadArtLoading),
        name == 'loading' ? findsOneWidget : findsNothing,
      );
      expect(
        find.byType(ZadEmptyState),
        name == 'learning' || name == 'failed' ? findsOneWidget : findsNothing,
      );
      await scrollThrough(tester);
    });
  }

  final reads = <String, Future<List<NotificationRead>> Function()>{
    'loading': () => Completer<List<NotificationRead>>().future,
    'empty': () async => <NotificationRead>[],
    'failed': () async => throw StateError('offline'),
    'full': () async => <NotificationRead>[
      for (var i = 0; i < 4; i++)
        NotificationRead(
          id: '$i',
          kind: ReadKind.values[i % 3],
          readAt: DateTime.utc(2026, 11, 30, 9),
          title: 'رحلة القاهرة - الرياض على الخطوط السعودية',
          date: '2026-12-25',
          time: '10:30',
          place: 'مستشفى السلام الدولي بالمعادي',
        ),
    ],
  };

  for (final MapEntry(key: name, value: read) in reads.entries) {
    testWidgets('today reads $name', (tester) async {
      await pump(
        tester,
        const NotificationReadsTodayScreen(),
        extra: <Override>[
          notificationReadsRepositoryProvider.overrideWithValue(_Reads(read)),
        ],
      );
      expect(find.byType(ZadHeroArt), findsOneWidget);
      expect(tester.takeException(), isNull);
      if (name == 'empty' || name == 'full') {
        await scrollThrough(tester);
      } else {
        expect(tester.hasRunningAnimations, isFalse);
      }
    });
  }

  testWidgets('the reads switches', (tester) async {
    await pump(
      tester,
      const NotificationReadsSwitchesScreen(),
      extra: <Override>[
        notificationReadsRepositoryProvider.overrideWithValue(
          _Reads(() async => <NotificationRead>[]),
        ),
      ],
    );
    expect(find.byType(ZadHeroArt), findsOneWidget);
    await scrollThrough(tester);
  });

  for (final (size, pictured) in <(Size, bool)>[
    (const Size(360, 800), true),
    (const Size(360, 640), false),
  ]) {
    testWidgets('sign-out dialog, ${size.height} high', (tester) async {
      await pump(tester, const Scaffold(body: SignOutTile()), size: size);
      await tester.tap(find.byType(SignOutTile));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.byType(ZadHeroArt), pictured ? findsOneWidget : findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  for (final (size, pictured) in <(Size, bool)>[
    (const Size(360, 800), true),
    (const Size(360, 640), false),
  ]) {
    testWidgets('purchase cycle dialog, ${size.height} high', (tester) async {
      await tester.runAsync(
        () => store.inventory.put(
          'i1',
          '{"id":"i1","item_name":"زيت عباد الشمس الكبير","quantity":1}',
        ),
      );
      await pump(
        tester,
        const ConsumptionPatternScreen(),
        extra: <Override>[
          consumptionPatternProvider.overrideWith((ref) async => _pattern),
        ],
        size: size,
      );
      final row = find.text('زيت عباد الشمس الكبير');
      await tester.scrollUntilVisible(
        row,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(ZadHeroArt),
        ),
        pictured ? findsOneWidget : findsNothing,
      );
      expect(tester.takeException(), isNull);
      // With the keyboard up the picture gives its room to the field.
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(ZadHeroArt),
        ),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the terms: a picture over the same words', (tester) async {
    await pump(tester, const TermsScreen());
    expect(find.byType(ZadHeroArt), findsOneWidget);
    expect(find.text('شروط الاستخدام واتفاقية المستخدم'), findsOneWidget);
    expect(find.textContaining('آخر تحديث: يوليو 2026'), findsOneWidget);
    await scrollThrough(tester);
  });
}
