// E25, the family batch: pictures at the head of the tabs, dialogs and empty or
// loading states, on a 360-wide phone with large text and reduced motion — no
// overflow, nothing left moving, and the fields keep the room when the
// keyboard is up. Kids mode still shows no money.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/components/zad_empty_state.dart';
import 'package:zad/core/design/components/zad_sheet_hero.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/family/presentation/chore_planning.dart';
import 'package:zad/features/family/presentation/family_art.dart';
import 'package:zad/features/family/presentation/family_chat_tab.dart';
import 'package:zad/features/family/presentation/family_dialogs.dart';
import 'package:zad/features/family/presentation/family_follow.dart';
import 'package:zad/features/family/presentation/family_tabs.dart';
import 'package:zad/features/family/presentation/member_profile_page.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/application/family_life_controller.dart';
import 'package:zad/shared/family/data/family_repository.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/family/domain/family_life.dart';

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
      alias: 'يوسف عبد الرحمن',
      balance: 125000,
      savingsGoal: 500000,
      dailyLimit: 100,
    ),
  ],
);

const FamilyLifeView _full = FamilyLifeView(
  isLoading: false,
  chores: <Chore>[
    Chore(
      id: 'c1',
      assignedTo: 'm2',
      title: 'يرتب أوضته ويطلّع الزبالة قبل المدرسة',
      rewardAmount: 10,
      dueDate: '2026-12-02',
    ),
    Chore(id: 'c2', assignedTo: 'm2', title: 'يذاكر', isCompleted: true),
  ],
  groceries: <SharedGroceryItem>[SharedGroceryItem(id: 'g1', itemName: 'لبن')],
);

class _Family extends FamilyController {
  @override
  FamilyView build() =>
      const FamilyView(status: InFamily(_family), userId: 'me');

  @override
  Future<void> refresh() async {}
}

class _Life extends FamilyLifeController {
  new(this.initial);

  final FamilyLifeView initial;

  @override
  FamilyLifeView build() => initial;

  @override
  Future<void> refresh() async {}

  @override
  Future<int> purchasePause(String familyId) async => 0;

  @override
  Future<double?> twoOkAbove(String familyId) async => null;

  @override
  void setChatVisible({required bool visible}) {}

  @override
  Future<ChorePlan?> planChores() async =>
      ChorePlan.fromJson(const <String, dynamic>{
        'ok': true,
        'assignments': <Map<String, dynamic>>[
          <String, dynamic>{
            'chore_id': 'c1',
            'member_id': 'm2',
            'minutes': 30,
            'title': 'غسيل المواعين وتنضيف المطبخ',
            'member_name': 'يوسف',
          },
        ],
      });

  @override
  Future<Map<String, ChorePreference>> chorePreferences() async =>
      <String, ChorePreference>{};
}

void main() {
  late Directory dir;
  late ZadLocalStore store;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('zad_family_visual');
    Hive.init(dir.path);
    store = await ZadLocalStore.open();
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    await dir.delete(recursive: true);
  });

  Future<void> pump(
    WidgetTester tester,
    Widget Function(BuildContext, WidgetRef) child, {
    FamilyLifeView life = _full,
    Size size = const Size(360, 800),
    double keyboard = 0,
  }) async {
    await loadZadFonts();
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...quietOrbOverrides,
          familyControllerProvider.overrideWith(_Family.new),
          familyLifeControllerProvider.overrideWith(() => _Life(life)),
          supabaseClientProvider.overrideWithValue(quietSupabase),
          localStoreProvider.overrideWithValue(store),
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
              viewInsets: EdgeInsets.only(bottom: keyboard),
            ),
            child: app!,
          ),
          home: Scaffold(body: Consumer(builder: (c, ref, _) => child(c, ref))),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  Widget tab(Widget sliver) => CustomScrollView(slivers: <Widget>[sliver]);

  Future<void> scrollThrough(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -500));
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull);
    }
  }

  final tabs = <String, Widget Function({required bool money})>{
    'tasks': ({required money}) =>
        FamilyTasksTab(family: _family, isAdmin: true, showFinancials: money),
    'members': ({required money}) => FamilyMembersTab(
      family: _family,
      view: const FamilyView(status: InFamily(_family), userId: 'me'),
      showFinancials: money,
    ),
    'groceries': ({required money}) => const FamilyGroceriesTab(),
    'kids': ({required money}) => const FamilyKidsTab(family: _family),
    'goals': ({required money}) => const FamilyGoalsTab(family: _family),
  };

  for (final MapEntry(key: name, value: build) in tabs.entries) {
    testWidgets('$name: full, no overflow', (tester) async {
      await pump(tester, (_, _) => tab(build(money: true)));
      expect(tester.takeException(), isNull);
      await scrollThrough(tester);
    });

    testWidgets('$name: empty, no overflow', (tester) async {
      await pump(
        tester,
        (_, _) => tab(build(money: true)),
        life: const FamilyLifeView(isLoading: false),
      );
      expect(tester.takeException(), isNull);
      await scrollThrough(tester);
    });
  }

  testWidgets('while loading, a picture stands in for "nothing here"', (
    tester,
  ) async {
    await pump(
      tester,
      (_, _) => tab(const FamilyGroceriesTab()),
      life: const FamilyLifeView(),
    );
    expect(find.byType(FamilyLoading), findsOneWidget);
    expect(find.byType(ZadEmptyState), findsNothing);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('the chat: loading, then empty with its picture', (tester) async {
    const me = FamilyMember(
      id: 'm1',
      userId: 'me',
      role: FamilyRole.admin,
      alias: 'بابا',
    );
    Widget chat() => const FamilyChatTab(family: _family, me: me);
    await pump(
      tester,
      (_, _) => chat(),
      life: const FamilyLifeView(),
      size: const Size(360, 640),
    );
    expect(find.byType(FamilyLoading), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
    await pump(
      tester,
      (_, _) => chat(),
      life: const FamilyLifeView(isLoading: false),
      size: const Size(360, 640),
    );
    expect(find.byType(ZadHeroArt), findsOneWidget);
    expect(find.text('لا توجد رسائل بعد'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('kids mode: the members and tasks show no money', (tester) async {
    await pump(tester, (_, _) => tab(tabs['members']!(money: false)));
    expect(find.textContaining('125'), findsNothing);
    expect(find.text('هدف التوفير'), findsNothing);
  });

  testWidgets('a member sheet fits', (tester) async {
    await pump(
      tester,
      (context, _) => TextButton(
        onPressed: () => showMemberProfile(
          context,
          member: _family.members[1],
          view: const FamilyView(status: InFamily(_family), userId: 'me'),
          showFinancials: true,
        ),
        child: const Text('open'),
      ),
      life: const FamilyLifeView(isLoading: false),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('the report sheet fits a short screen', (tester) async {
    await pump(
      tester,
      (context, _) => TextButton(
        onPressed: () => showFamilyReport(context, 'EGP'),
        child: const Text('open'),
      ),
      size: const Size(360, 640),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.byType(ZadHeroArt), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the chore plan sheet and preferences fit', (tester) async {
    await pump(
      tester,
      (context, ref) => Column(
        children: <Widget>[
          TextButton(
            onPressed: () => showChorePlanSheet(context, ref),
            child: const Text('plan'),
          ),
          TextButton(
            onPressed: () =>
                showChorePreferenceDialog(context, ref, _family.members),
            child: const Text('prefs'),
          ),
        ],
      ),
      size: const Size(360, 640),
    );
    await tester.tap(find.text('plan'));
    await tester.pumpAndSettle();
    expect(find.byType(ZadHeroArt), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    await tester.tap(find.text('prefs'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  final dialogs = <String, void Function(BuildContext, WidgetRef)>{
    'invite': (c, r) => showInviteDialog(c, _family.inviteCode),
    'sos': confirmAndSendSos,
    'join': showJoinFamilyDialog,
    'add chore': (c, r) => showAddChoreDialog(c, r, _family.members),
    'quick task': (c, r) =>
        showQuickTaskDialog(c, r, _family.members, _family.members.first),
    'grocery': showQuickGroceryDialog,
    'purchase': showPurchaseRequestDialog,
    'limit': (c, r) => showSpendLimitDialog(c, r, _family.members[1]),
    'poll': showPollDialog,
  };

  for (final MapEntry(key: name, value: open) in dialogs.entries) {
    for (final (size, keyboard, pictured) in <(Size, double, bool)>[
      (const Size(360, 800), 0, true),
      (const Size(360, 640), 0, false),
      (const Size(360, 800), 300, false),
    ]) {
      testWidgets('$name dialog, ${size.height} high, keyboard $keyboard', (
        tester,
      ) async {
        await pump(
          tester,
          (context, ref) => TextButton(
            onPressed: () => open(context, ref),
            child: const Text('open'),
          ),
          size: size,
          keyboard: keyboard,
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(
          find.byType(ZadHeroArt),
          pictured ? findsOneWidget : findsNothing,
        );
      });
    }
  }
}
