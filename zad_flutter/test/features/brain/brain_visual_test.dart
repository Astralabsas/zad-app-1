// E25, batch B4: pictures on the brain's pages and sheets, the dossier, the
// parent's report, the first-goal sheet and the modes cards, with their
// dialogs, loading, empty and error states — on a 360x640 phone with large
// text and reduced motion: no overflow, nothing left moving.

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/components/zad_art_loading.dart';
import 'package:zad/core/design/components/zad_empty_state.dart';
import 'package:zad/core/design/components/zad_idle_motion.dart';
import 'package:zad/core/design/components/zad_sheet_hero.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/brain/application/agent_actions_controller.dart';
import 'package:zad/features/brain/application/brain_health_controller.dart';
import 'package:zad/features/brain/application/guard_events_controller.dart';
import 'package:zad/features/brain/data/held_messages_remote.dart';
import 'package:zad/features/brain/domain/agent_action.dart';
import 'package:zad/features/brain/domain/brain_health.dart';
import 'package:zad/features/brain/domain/guard_event.dart';
import 'package:zad/features/brain/domain/held_messages.dart';
import 'package:zad/features/brain/presentation/agent_action_log_screen.dart';
import 'package:zad/features/brain/presentation/brain_health_screen.dart';
import 'package:zad/features/brain/presentation/guard_events_screen.dart';
import 'package:zad/features/brain/presentation/memory_screen.dart';
import 'package:zad/features/brain/presentation/profile_sheet.dart';
import 'package:zad/features/brain/presentation/staff_screen.dart';
import 'package:zad/features/brain/presentation/why_changed_sheet.dart';
import 'package:zad/features/family/presentation/parent_report_section.dart';
import 'package:zad/features/goals/presentation/life_goal_picker_sheet.dart';
import 'package:zad/features/intelligence/presentation/executive_dossier_sheet.dart';
import 'package:zad/features/modes/presentation/modes_cards.dart';
import 'package:zad/shared/brain/application/memory_controller.dart';
import 'package:zad/shared/brain/data/memory_repository.dart';
import 'package:zad/shared/brain/domain/customer_profile.dart';
import 'package:zad/shared/brain/domain/memory_note.dart';
import 'package:zad/shared/budget/application/budget_controller.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/application/parent_digest_provider.dart';
import 'package:zad/shared/family/data/family_repository.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/family/domain/parent_digest.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';
import 'package:zad/shared/modes/application/modes_controller.dart';
import 'package:zad/shared/modes/domain/modes.dart';
import 'package:zad/shared/transactions/application/transactions_controller.dart';

import '../../support/fonts.dart';
import '../../support/quiet_household.dart';

final DateTime _now = DateTime.utc(2026, 11, 30, 12);

const String _long =
    'ملاحظة طويلة جدًا عن عادات البيت وصرفه في آخر الأسبوع وإزاي بتتغير';

class _Memory extends MemoryController {
  new(this.view);

  final MemoryView view;

  @override
  MemoryView build() => view;

  @override
  Future<void> refresh() async {}
}

class _Actions extends AgentActionsController {
  new(this.view);

  final AgentActionsView view;

  @override
  AgentActionsView build() => view;

  @override
  Future<void> refresh() async {}
}

class _Health extends BrainHealthController {
  new(this.view);

  final BrainHealthView view;

  @override
  BrainHealthView build() => view;

  @override
  Future<bool> refresh() async => true;
}

class _Modes extends ModesController {
  new(this.view);

  final ModesView view;

  @override
  ModesView build() => view;

  @override
  Future<void> refresh() async {}
}

class _Budget extends BudgetController {
  @override
  BudgetView build() => const BudgetView();
}

class _Family extends FamilyController {
  @override
  FamilyView build() => const FamilyView(status: NoFamily(), userId: 'me');
}

class _Transactions extends TransactionsController {
  @override
  TransactionsView build() => const TransactionsView();
}

final BrainHealth _stalled = BrainHealth(
  now: _now,
  reasons: BrainHealthReason.values,
  lastProactiveAt: DateTime.utc(2026, 11, 20),
  runsLast7Days: 40,
  failedRunsLast7Days: 12,
  lastFailureKind: BrainFailureKind.providerBusy,
  overdueTasks: 3,
  pendingTasksCount: 4,
  failedTasksLast7Days: 2,
  queueRowsLast7Days: 1,
  insightsLast7Days: 5,
  pendingInsights: 2,
  activeGoals: 2,
  driftLast7Days: 1,
  requestsToday: 90,
  tokensToday: 150000,
);

void main() {
  late Directory dir;
  late ZadLocalStore store;

  setUpAll(() async {
    tz_data.initializeTimeZones();
    await initializeDateFormatting('ar');
  });

  setUp(() async {
    // Loops on, so that only reduced motion keeps things still.
    ZadIdleMotion.loops = true;
    dir = await Directory.systemTemp.createTemp('zad_brain_visual');
    Hive.init(dir.path);
    store = await ZadLocalStore.open();
  });

  tearDown(() async {
    ZadIdleMotion.loops = false;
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
          nowProvider.overrideWithValue(() => _now),
          accountCountryProvider.overrideWithValue('SA'),
          accountTimeZoneProvider.overrideWithValue('Africa/Cairo'),
          budgetControllerProvider.overrideWith(_Budget.new),
          familyControllerProvider.overrideWith(_Family.new),
          transactionsControllerProvider.overrideWith(_Transactions.new),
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

  Future<void> settled(WidgetTester tester) async {
    expect(tester.takeException(), isNull);
    // A scroll bar or an overscroll may still be settling.
    await tester.pump(const Duration(seconds: 2));
    // A row under the finger: its highlight fades out after the scroll.
    await tester.pump(const Duration(seconds: 1));
    expect(tester.hasRunningAnimations, isFalse);
  }

  Future<void> scrollThrough(WidgetTester tester, [Finder? scrollable]) async {
    expect(tester.takeException(), isNull);
    final target = scrollable ?? find.byType(Scrollable).first;
    for (var i = 0; i < 12; i++) {
      await tester.drag(target, const Offset(0, -300));
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull);
    }
    await settled(tester);
  }

  /// A page with one button that opens a sheet or a dialog.
  Widget opener(void Function(BuildContext, WidgetRef) open) => Scaffold(
    body: Consumer(
      builder: (context, ref, _) => TextButton(
        onPressed: () => open(context, ref),
        child: const Text('open'),
      ),
    ),
  );

  Future<void> tapOpen(WidgetTester tester) async {
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  Override memory(MemoryView view) =>
      memoryControllerProvider.overrideWith(() => _Memory(view));

  const note = MemoryNote(
    id: 'n1',
    scope: 'spending_pattern',
    note: _long,
    evidenceCount: 3,
  );

  for (final (name, view) in <(String, MemoryView)>[
    (
      'loading',
      const MemoryView(snapshot: MemorySnapshot(), isRefreshing: true),
    ),
    ('empty', const MemoryView(snapshot: MemorySnapshot(), hasFetched: true)),
    (
      'full, with a failed read',
      const MemoryView(
        snapshot: MemorySnapshot(notes: <MemoryNote>[note]),
        hasFetched: true,
        error: 'offline',
      ),
    ),
  ]) {
    testWidgets('memory $name', (tester) async {
      await pump(tester, const MemoryScreen(), extra: <Override>[memory(view)]);
      expect(find.byType(ZadHeroArt), findsOneWidget);
      if (name == 'loading') {
        await tester.scrollUntilVisible(
          find.byType(ZadArtLoading),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.byType(CircularProgressIndicator), findsNothing);
      }
      await scrollThrough(tester);
    });
  }

  testWidgets('forget dialog on a short screen', (tester) async {
    await pump(
      tester,
      const MemoryScreen(),
      extra: <Override>[
        memory(
          const MemoryView(
            snapshot: MemorySnapshot(notes: <MemoryNote>[note]),
            hasFetched: true,
          ),
        ),
      ],
    );
    final forget = find.byTooltip('انسى دي');
    await tester.scrollUntilVisible(
      forget,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(forget);
    await tester.pumpAndSettle();
    await tester.tap(forget);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    await settled(tester);
  });

  testWidgets('the profile form, with the keyboard', (tester) async {
    await pump(
      tester,
      opener(
        (context, _) => unawaited(
          showProfileSheet(context, const CustomerProfile(dialect: 'SA')),
        ),
      ),
    );
    await tapOpen(tester);
    expect(find.byType(ZadSheetHero), findsOneWidget);
    await tester.tap(find.byType(TextField).first);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isTrue);
    await scrollThrough(tester, find.byType(SingleChildScrollView).last);
  });

  final staff = <String, Future<List<StaffNote>> Function()>{
    'loading': () => Completer<List<StaffNote>>().future,
    'empty': () async => <StaffNote>[],
    'failed': () async => throw StateError('offline'),
    'full': () async => staffFeed(<Map<String, dynamic>>[
      for (final sender in <String>[
        'pantry',
        'pharmacy',
        'finance',
        'family',
        'home',
        'research',
        'brain',
      ])
        <String, dynamic>{
          'sender': sender,
          'subject': _long,
          'detail': _long,
          'created_at': '2026-11-30T05:00:00Z',
        },
    ]),
  };

  for (final MapEntry(key: name, value: read) in staff.entries) {
    testWidgets('staff $name', (tester) async {
      await pump(
        tester,
        const StaffScreen(),
        extra: <Override>[staffNotesProvider.overrideWith((ref) => read())],
      );
      if (name == 'loading') {
        await tester.scrollUntilVisible(
          find.byType(ZadArtLoading),
          200,
          scrollable: find.byType(Scrollable).first,
        );
      }
      await scrollThrough(tester);
    });
  }

  final action = AgentAction(
    id: '1',
    toolName: 'log_transaction',
    source: 'voice',
    status: 'applied',
    createdAt: DateTime.utc(2026, 11, 30, 11),
    targetTable: 'zad_transactions',
    targetId: 'row',
    resultSummary: _long,
  );

  for (final (name, view) in <(String, AgentActionsView)>[
    (
      'loading',
      const AgentActionsView(items: <AgentAction>[], isRefreshing: true),
    ),
    ('empty', const AgentActionsView(items: <AgentAction>[])),
    (
      'failed',
      const AgentActionsView(items: <AgentAction>[], error: 'offline'),
    ),
    ('full', AgentActionsView(items: <AgentAction>[action])),
  ]) {
    testWidgets('action log $name', (tester) async {
      await pump(
        tester,
        const AgentActionLogScreen(),
        extra: <Override>[
          agentActionsControllerProvider.overrideWith(() => _Actions(view)),
        ],
      );
      expect(
        find.byType(ZadArtLoading),
        name == 'loading' ? findsOneWidget : findsNothing,
      );
      if (name == 'full') {
        final undo = find.text('ارجع فيه');
        await tester.ensureVisible(undo);
        await tester.pumpAndSettle();
        await tester.tap(undo);
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('استنى'));
        await tester.pumpAndSettle();
      }
      await scrollThrough(tester);
    });
  }

  for (final (name, view) in <(String, BrainHealthView)>[
    ('loading', const BrainHealthView(isLoading: true)),
    ('failed', const BrainHealthView(failed: true)),
    ('full', BrainHealthView(health: _stalled)),
  ]) {
    testWidgets('brain health $name', (tester) async {
      await pump(
        tester,
        const BrainHealthScreen(),
        extra: <Override>[
          brainHealthControllerProvider.overrideWith(() => _Health(view)),
          heldThisWeekProvider.overrideWith((ref) async => <HeldLine>[]),
        ],
      );
      expect(find.byType(CircularProgressIndicator), findsNothing);
      if (name == 'full') {
        await scrollThrough(tester);
      } else {
        await settled(tester);
      }
    });
  }

  final guards = <String, Future<GuardEventsSnapshot> Function()>{
    'loading': () => Completer<GuardEventsSnapshot>().future,
    'empty': () async => const GuardEventsSnapshot(
      recent: <GuardEvent>[],
      countsByReason: <String, int>{},
    ),
    'failed': () async => throw StateError('offline'),
    'full': () async => GuardEventsSnapshot(
      recent: <GuardEvent>[
        GuardEvent(
          id: '1',
          kind: 'inventory.consumed',
          reason: 'qty_too_large',
          createdAt: DateTime.utc(2026, 11, 30, 9),
          tool: 'update_inventory_qty',
        ),
      ],
      countsByReason: const <String, int>{'qty_too_large': 3},
    ),
  };

  for (final MapEntry(key: name, value: read) in guards.entries) {
    testWidgets('guard events $name', (tester) async {
      await pump(
        tester,
        const GuardEventsScreen(),
        extra: <Override>[guardEventsProvider.overrideWith((ref) => read())],
      );
      expect(find.byType(ZadHeroArt), findsOneWidget);
      await scrollThrough(tester);
    });
  }

  final mutations = <String, Future<List<BrainMutation>> Function()>{
    'loading': () => Completer<List<BrainMutation>>().future,
    'empty': () async => <BrainMutation>[],
    'full': () async => <BrainMutation>[
      for (var i = 0; i < 5; i++)
        (
          toolLabel: 'تسجيل مصروف',
          subject: _long,
          change: _long,
          trigger: 'cron',
          at: DateTime.utc(2026, 11, 29),
        ),
    ],
  };

  for (final MapEntry(key: name, value: read) in mutations.entries) {
    testWidgets('why changed $name', (tester) async {
      await pump(
        tester,
        opener((context, _) => openWhyChanged(context)),
        extra: <Override>[
          recentBrainMutationsProvider.overrideWith((ref) => read()),
        ],
      );
      await tapOpen(tester);
      expect(find.byType(ZadSheetHero), findsOneWidget);
      expect(
        find.byType(ZadArtLoading),
        name == 'loading' ? findsOneWidget : findsNothing,
      );
      await scrollThrough(tester, find.byType(SingleChildScrollView).last);
    });
  }

  testWidgets('the dossier: drawings, no emoji on the sheet', (tester) async {
    await pump(
      tester,
      opener(
        (context, _) => unawaited(
          showExecutiveDossierSheet(
            context,
            ExecutiveDossier(
              issuedOn: DateTime(2026, 11, 30),
              totalSpent: 1250000,
              safeDailySpend: 120,
              familyMembers: 4,
              lowStockItems: 2,
              adherencePct: 91,
              currency: 'ج.م',
            ),
          ),
        ),
      ),
    );
    await tapOpen(tester);
    expect(find.byType(ZadHeroArt), findsOneWidget);
    expect(
      find.textContaining(RegExp(r'[\u{1F300}-\u{1FAFF}]', unicode: true)),
      findsNothing,
    );
    await scrollThrough(tester, find.byType(SingleChildScrollView).last);
  });

  for (final (name, read) in <(String, Future<List<ParentDigest>> Function())>[
    ('loading', () => Completer<List<ParentDigest>>().future),
    (
      'full',
      () async => <ParentDigest>[
        for (final week in <String>['2026-11-23', '2026-11-16'])
          ParentDigest(
            childUserId: 'sara',
            childAlias: 'سارة عبد الرحمن محمد عبد العزيز',
            weekStart: week,
            totalSpent: 1250000,
            txCount: 40,
            topCategory: 'مواصلات',
            deltaVsPrevPct: 30,
            dailyLimitExceeded: 2,
            summaryText: _long,
          ),
      ],
    ),
  ]) {
    testWidgets('parent report $name', (tester) async {
      await pump(
        tester,
        const Scaffold(
          body: SingleChildScrollView(
            padding: EdgeInsets.all(16),
            child: ParentReportSection(
              family: Family(
                id: 'f1',
                inviteCode: 'ZAD-1',
                members: <FamilyMember>[],
              ),
            ),
          ),
        ),
        extra: <Override>[parentDigestsProvider.overrideWith((ref) => read())],
      );
      await scrollThrough(tester);
    });
  }

  testWidgets('the first-goal sheet, with the keyboard', (tester) async {
    await pump(
      tester,
      opener((context, _) => unawaited(showLifeGoalPickerSheet(context))),
    );
    await tapOpen(tester);
    expect(find.byType(ZadSheetHero), findsOneWidget);
    await tester.ensureVisible(find.byType(TextField));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(TextField));
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isTrue);
    await scrollThrough(tester, find.byType(SingleChildScrollView).last);
  });

  Override modes(ModesView view) =>
      modesControllerProvider.overrideWith(() => _Modes(view));

  const slots = Scaffold(
    body: SingleChildScrollView(
      padding: EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          BrokeModeSlot(offerEntry: true),
          SizedBox(height: 12),
          SavingsChallengeSlot(offerEntry: true, offerStop: true),
        ],
      ),
    ),
  );

  testWidgets('modes: the running cards and the stop dialog', (tester) async {
    await pump(
      tester,
      slots,
      extra: <Override>[
        modes(
          ModesView(
            broke: BrokeMode(
              endsAt: _now.add(const Duration(days: 3)),
              dailyCap: 150000,
              currency: 'ج.م',
            ),
            challenge: SavingsChallenge(
              id: 'c1',
              startedOn: DateTime.utc(2026, 11, 20),
              dailyCap: 150000,
              currency: 'ج.م',
              streak: 12,
              daysWon: 14,
              bestStreak: 12,
            ),
          ),
        ),
      ],
    );
    final stop = find.text('إيقاف التحدي');
    await tester.ensureVisible(stop);
    await tester.pumpAndSettle();
    await tester.tap(stop);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('إلغاء'));
    await tester.pumpAndSettle();
    await scrollThrough(tester);
  });

  for (final (name, button) in <(String, String)>[
    ('broke mode', 'فعّل وضع الطوارئ'),
    ('challenge', 'ابدأ التحدي'),
  ]) {
    for (final height in <double>[640, 800]) {
      testWidgets('modes: the $name dialog keeps its field, $height high', (
        tester,
      ) async {
        await pump(
          tester,
          slots,
          extra: <Override>[modes(const ModesView())],
          size: Size(360, height),
        );
        expect(find.byType(ZadEmptyState), findsNothing);
        final open = find.widgetWithText(OutlinedButton, button);
        await tester.ensureVisible(open);
        await tester.pumpAndSettle();
        await tester.tap(open);
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(
          find.byType(ZadHeroArt),
          height >= 700 ? findsOneWidget : findsNothing,
        );
        await tester.ensureVisible(find.byType(TextField));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(TextField));
        await tester.pump();
        EditableTextState field() =>
            tester.state<EditableTextState>(find.byType(EditableText));
        final before = field();
        tester.view.viewInsets = const FakeViewPadding(bottom: 300);
        await tester.pumpAndSettle();
        expect(find.byType(ZadHeroArt), findsNothing);
        expect(field(), same(before));
        expect(before.widget.focusNode.hasFocus, isTrue);
        await settled(tester);
      });
    }
  }
}
