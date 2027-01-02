// E27b: a member's profile page — the character inside the score ring, the
// server's score and nothing computed here, the three tabs with real empty
// states, who looks after the member, and no money for a child.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/generated/zad_l10n_ar.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/family/presentation/member_profile_page.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/application/family_format.dart';
import 'package:zad/shared/family/application/family_life_controller.dart';
import 'package:zad/shared/family/application/member_scores_provider.dart';
import 'package:zad/shared/family/data/family_repository.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/family/domain/family_life.dart';
import 'package:zad/shared/family/domain/member_score.dart';
import 'package:zad/shared/worlds/application/world_views.dart';
import 'package:zad/shared/worlds/domain/family_roster.dart';
import 'package:zad/shared/worlds/presentation/family_characters.dart';

import '../../support/fonts.dart';
import '../../support/quiet_household.dart';

const Family _family = Family(
  id: 'f1',
  inviteCode: 'ZAD-1A2B3C4D5E',
  members: <FamilyMember>[
    FamilyMember(id: 'm1', userId: 'me', role: FamilyRole.admin, alias: 'بابا'),
    FamilyMember(
      id: 'm2',
      userId: 'hamza',
      role: FamilyRole.child,
      alias: 'حمزة',
      balance: 777000,
      savingsGoal: 5000000,
      memberKind: 'child',
      birthYear: 2015,
    ),
    FamilyMember(
      id: 'm3',
      userId: 'sara',
      role: FamilyRole.member,
      alias: 'سارة',
    ),
    FamilyMember(
      id: 'm4',
      userId: 'nobody',
      role: FamilyRole.member,
      alias: 'فرد من العيلة',
    ),
  ],
);

class _Family extends FamilyController {
  @override
  FamilyView build() =>
      const FamilyView(status: InFamily(_family), userId: 'me');

  @override
  Future<void> refresh() async {}
}

final List<(String, bool)> childModeCalls = <(String, bool)>[];

class _AdminFamily extends _Family {
  @override
  Future<bool> setChildMode(FamilyMember member, {required bool on}) async {
    childModeCalls.add((member.id, on));
    return true;
  }
}

class _Life extends FamilyLifeController {
  @override
  FamilyLifeView build() => const FamilyLifeView(
    isLoading: false,
    chores: <Chore>[
      Chore(id: 'c1', assignedTo: 'm2', title: 'يرتب أوضته', isCompleted: true),
      Chore(id: 'c2', assignedTo: 'm2', title: 'يذاكر'),
    ],
  );

  @override
  Future<void> refresh() async {}

  @override
  void setChatVisible({required bool visible}) {}
}

const FamilyMemberScores _scores = FamilyMemberScores(<String, MemberScore>{
  'm2': MemberScore(
    percent: 67,
    chores: 0.75,
    tasbiha: 0.5,
    done: 3,
    total: 4,
    trees: 1,
    invitedByName: 'بابا',
    iAmResponsible: true,
  ),
});

void main() {
  late Directory dir;
  late ZadLocalStore store;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('zad_member_profile');
    Hive.init(dir.path);
    store = await ZadLocalStore.open();
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    await dir.delete(recursive: true);
  });

  Future<void> open(
    WidgetTester tester,
    String memberId, {
    Size size = const Size(360, 800),
    FamilyMemberScores scores = _scores,
    bool viewerIsAdmin = true,
    int? openTasks,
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
          familyControllerProvider.overrideWith(_AdminFamily.new),
          familyLifeControllerProvider.overrideWith(_Life.new),
          familyMemberScoresProvider.overrideWith((_) async => scores),
          familyRosterProvider.overrideWith(
            (_) async => FamilyRoster.tryParse(<String, dynamic>{
              'ok': true,
              'members': <Map<String, dynamic>>[
                <String, dynamic>{
                  'id': memberId,
                  'user_id': 'u',
                  'name': 'x',
                  'kind': 'adult',
                  'role': 'member',
                  'open_tasks': ?openTasks,
                },
              ],
            }),
          ),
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
            ),
            child: app!,
          ),
          home: MemberProfilePage(
            memberId: memberId,
            viewerIsAdmin: viewerIsAdmin,
            viewerIsAdult: true,
            viewerUserId: 'me',
            showFinancials: false,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('shows the server score, the tasks and who looks after them', (
    tester,
  ) async {
    await open(tester, 'm2');
    expect(find.byKey(const ValueKey<String>('profile-score')), findsOneWidget);
    expect(find.text('67%'), findsOneWidget);
    // The figure reads the same chores the lists draw (1 of 2), not the score.
    expect(find.text('1/2'), findsOneWidget);
    expect(find.text('1'), findsWidgets);
    expect(find.text('مسؤوله: بابا'), findsOneWidget);
    expect(find.byType(FamilyCharacter), findsOneWidget);
    // Tasks tab: both lists.
    expect(find.text('يرتب أوضته'), findsOneWidget);
    expect(find.text('يذاكر'), findsOneWidget);
    // A child's money is nowhere on the page.
    expect(find.textContaining('777'), findsNothing);
    expect(find.textContaining('5000'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the title counts chores; tasks with Zad are their own line', (
    tester,
  ) async {
    await open(tester, 'm3', openTasks: 3);
    expect(find.text(ZadL10nAr().profileUpcomingTitle('0')), findsOneWidget);
    expect(find.text('و3 مهام تانية مع زاد'), findsOneWidget);
    expect(find.text('مفيش مهام جاية.'), findsNothing);
  });

  testWidgets('no shared count: the chores alone, as before', (tester) async {
    await open(tester, 'm2');
    expect(find.text(ZadL10nAr().profileUpcomingTitle('1')), findsOneWidget);
    final more = find.byKey(const ValueKey<String>('profile-more-tasks'));
    expect(more, findsNothing);
  });

  testWidgets('child mode switch: admin sees it and it calls the door', (
    tester,
  ) async {
    childModeCalls.clear();
    await open(tester, 'm3', size: const Size(360, 2400));
    await tester.tap(find.byKey(const ValueKey<String>('profile-tab-2')));
    await tester.pump(const Duration(milliseconds: 400));
    final sw = find.byType(Switch);
    expect(sw, findsOneWidget);
    await tester.tap(sw);
    await tester.pump();
    expect(childModeCalls, <(String, bool)>[('m3', true)]);
  });

  testWidgets('child mode switch: a non-admin does not see it', (tester) async {
    await open(tester, 'm3', viewerIsAdmin: false);
    await tester.tap(find.byKey(const ValueKey<String>('profile-tab-2')));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(Switch), findsNothing);
  });

  testWidgets('a member the server could not score shows a dash, not zero', (
    tester,
  ) async {
    await open(tester, 'm3');
    expect(find.text('—'), findsOneWidget);
    expect(find.text('0%'), findsNothing);
    expect(find.textContaining('لسه مفيش حاجة تتحسب'), findsOneWidget);
    expect(find.textContaining('مسؤوله:'), findsNothing);
    // Empty states, not blank lists.
    expect(find.text('لسه مفيش مهمة اتنجزت.'), findsOneWidget);
    expect(find.text('مفيش مهام جاية.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a name the server only defaulted shows the role, and a rename', (
    tester,
  ) async {
    await open(tester, 'm4');
    expect(find.text('فرد من العيلة'), findsNothing);
    expect(find.text(ZadL10nAr().memberRoleMember), findsWidgets);
    // The admin viewing can rename; the dialog opens empty for a default.
    await tester.tap(find.byKey(const ValueKey<String>('profile-rename')));
    await tester.pump(const Duration(milliseconds: 400));
    final field = tester.widget<TextField>(
      find.byKey(const ValueKey<String>('profile-rename-field')),
    );
    expect(field.controller!.text, isEmpty);
    expect(isDefaultFamilyAlias('رب الأسرة'), isTrue);
    expect(isDefaultFamilyAlias('سارة'), isFalse);
  });

  testWidgets('the trees tab has a real empty state; tabs are 48dp tall', (
    tester,
  ) async {
    await open(tester, 'm3');
    final tab = find.byKey(const ValueKey<String>('profile-tab-1'));
    expect(tester.getSize(tab).height, greaterThanOrEqualTo(48));
    await tester.tap(tab);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('لسه مفيش شجرة تسبيح'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('profile-tab-2')));
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the header fits a 360x640 phone at text scale 1.3', (
    tester,
  ) async {
    const wide = FamilyMemberScores(<String, MemberScore>{
      'm2': MemberScore(
        percent: 100,
        chores: 1,
        tasbiha: 1,
        done: 128,
        total: 128,
        trees: 128,
        invitedByName: 'عبدالرحمن محمد عبدالله الشريف',
        iAmResponsible: true,
      ),
    });
    await open(tester, 'm2', size: const Size(360, 640), scores: wide);
    expect(find.byKey(const ValueKey<String>('profile-score')), findsOneWidget);
    // Any RenderFlex overflow is reported here as a test failure.
    expect(tester.takeException(), isNull);
  });
}
