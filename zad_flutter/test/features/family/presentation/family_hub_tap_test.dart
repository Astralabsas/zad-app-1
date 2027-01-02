// Every row of the family tab's blocks that family_hub_test does not tap: the
// activity rows, what needs the family, and the places that open a card, a
// screen or the report.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/family/presentation/family_chat_screen.dart';
import 'package:zad/features/family/presentation/family_council_card.dart';
import 'package:zad/features/family/presentation/family_custody_card.dart';
import 'package:zad/features/family/presentation/family_home_links_card.dart';
import 'package:zad/features/family/presentation/family_hub.dart';
import 'package:zad/features/family/presentation/family_presence_card.dart';
import 'package:zad/features/family/presentation/family_sections.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/application/family_life_controller.dart';
import 'package:zad/shared/family/data/council_remote.dart';
import 'package:zad/shared/family/data/custody_remote.dart';
import 'package:zad/shared/family/data/family_life_remote.dart';
import 'package:zad/shared/family/data/family_links_remote.dart';
import 'package:zad/shared/family/data/family_repository.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/family/domain/family_life.dart';
import 'package:zad/shared/market/application/shown_currency.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/presence/application/presence_controller.dart';
import 'package:zad/shared/presence/domain/presence.dart';
import 'package:zad/shared/staff/staff_card.dart';
import 'package:zad/shared/worlds/application/family_stock_views.dart';
import 'package:zad/shared/worlds/application/world_views.dart';
import 'package:zad/shared/worlds/domain/family_home.dart';
import 'package:zad/shared/worlds/domain/family_stock.dart';
import 'package:zad/shared/worlds/presentation/family_stock_card.dart';
import 'package:zad/shared/worlds/zad_world.dart';

import '../../../support/fonts.dart';
import '../../../support/quiet_household.dart';
import '../../../support/tap_app.dart';

const Family _family = Family(
  id: 'f1',
  inviteCode: 'ZAD-1',
  members: <FamilyMember>[
    FamilyMember(id: 'm1', userId: 'me', role: FamilyRole.admin, alias: 'بابا'),
    FamilyMember(id: 'm2', userId: 'u2', role: FamilyRole.child, alias: 'سارة'),
  ],
);

class _Family extends FamilyController {
  @override
  FamilyView build() =>
      const FamilyView(status: InFamily(_family), userId: 'me');

  @override
  Future<void> refresh() async {}
}

class _Life extends FamilyLifeController {
  @override
  FamilyLifeView build() => FamilyLifeView(
    isLoading: false,
    messages: <FamilyMessage>[
      FamilyMessage(
        id: 'x1',
        senderId: 'm2',
        message: 'وصلت البيت',
        type: FamilyMessageType.text,
        createdAt: DateTime.now().subtract(const Duration(minutes: 3)),
      ),
      const FamilyMessage(
        id: 'r1',
        senderId: 'm2',
        message: 'عايزة لعبة',
        type: FamilyMessageType.purchaseRequest,
        metadata: '{"status":"pending"}',
      ),
    ],
    chores: <Chore>[
      const Chore(id: 'c1', assignedTo: 'm1', title: 'الطبق'),
      Chore(
        id: 'c2',
        assignedTo: 'm2',
        title: 'الغرفة',
        isCompleted: true,
        completedBy: 'u2',
        completedAt: DateTime.now().subtract(const Duration(hours: 1)),
      ),
    ],
  );

  @override
  Future<void> refresh() async {}
}

/// The report asks it for the scores first; failing there stops before the
/// PDF and the share sheet.
class _NoScores extends Fake implements FamilyLifeRemote {
  final List<String> asked = <String>[];

  @override
  Future<Map<String, dynamic>> memberScores(String familyId) async {
    asked.add(familyId);
    throw const SocketException('offline');
  }
}

const CouncilState _council = (
  enabled: true,
  inFamily: true,
  canOpenProtected: false,
  sessions: <CouncilSession>[
    (
      id: 's1',
      topic: 'الأكل النهارده',
      domain: 'general',
      options: <String>['فول', 'كشري'],
      status: 'open',
      closesAt: null,
      mine: false,
      canResolve: false,
      canVeto: false,
      myVotes: <String, CouncilVote>{},
      voted: 0,
      members: 2,
      decision: null,
      iGaveWay: false,
      canRate: false,
      outcome: null,
    ),
  ],
);

void main() {
  setUpAll(loadZadFonts);
  final l = lookupZadL10n(const Locale('ar'));

  late Directory dir;
  late ZadLocalStore store;
  late _NoScores scores;
  final opened = <String>[];

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('zad_family_hub_tap');
    Hive.init(dir.path);
    store = await ZadLocalStore.open();
    scores = _NoScores();
    opened.clear();
    Future<void> Function(BuildContext) record(String name) =>
        (_) async => opened.add(name);
    ZadScreens.showFamilySavingsScreen = record('savings');
    ZadScreens.showAchievementsScreen = record('achievements');
    ZadScreens.showTasbihaScreen = record('tasbiha');
    ZadScreens.worldScreen = (w) => record(w.name);
  });

  tearDown(() async {
    ZadScreens.worldScreen = (_) => null;
    await Hive.deleteFromDisk();
    await dir.delete(recursive: true);
  });

  Future<void> pump(WidgetTester tester) => pumpTapApp(
    tester,
    Scaffold(
      body: ListView(
        children: <Widget>[
          const FamilyActivity(family: _family, showFinancials: true),
          const FamilyNeeds(isParent: true, showFinancials: true),
          FamilyPlaces(
            family: _family,
            me: _family.members.first,
            isParent: true,
            showFinancials: true,
          ),
        ],
      ),
    ),
    // Tall enough that every row is on screen at once.
    size: const Size(412, 2600),
    overrides: [
      ...quietOrbOverrides,
      supabaseClientProvider.overrideWithValue(quietSupabase),
      localStoreProvider.overrideWithValue(store),
      familyControllerProvider.overrideWith(_Family.new),
      familyLifeControllerProvider.overrideWith(_Life.new),
      familyLifeRemoteProvider.overrideWithValue(scores),
      shownCurrencyProvider.overrideWithValue('ج.م'),
      familyHomeProvider.overrideWith(
        (ref) async => const FamilyHome(
          numbers: <String, double?>{
            'medicines_visible': 4,
            'budget_total': 5000,
          },
        ),
      ),
      familyMoneyViewProvider.overrideWith((ref) async => null),
      familyStockProvider.overrideWith(
        (ref) async => const FamilyStock(
          items: 3,
          low: 1,
          out: 0,
          expiring: 0,
          lowItems: [],
          members: [],
        ),
      ),
      presenceViewProvider.overrideWith(
        (ref) async => (
          eligible: true,
          share: false,
          state: Whereabouts.values.first,
          source: null,
          updatedAt: null,
          isHead: true,
          wifi: null,
          members: <HomeMember>[],
        ),
      ),
      familyLinksProvider.overrideWith(
        (ref) async => (canManage: true, links: <HomeLink>[]),
      ),
      familyCustodyProvider.overrideWith(
        (ref) async => (
          canManage: true,
          canMessage: false,
          links: <Named>[(id: 'l1', name: 'البيت التاني')],
          myChildren: <Named>[],
          children: <CustodyChild>[],
        ),
      ),
      familyCouncilProvider.overrideWith((ref) async => _council),
    ],
  );

  /// Realtime and store timers a pushed page left behind.
  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 51));
    await tester.pump(const Duration(seconds: 7));
  }

  Future<void> opensPage(WidgetTester tester, Finder row, Finder page) async {
    await tester.tap(row);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(page, findsOneWidget);
    Navigator.of(tester.element(page)).pop();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(page, findsNothing);
  }

  Finder key(String k) => find.byKey(ValueKey<String>(k));

  Finder section(FamilySection s) =>
      find.byWidgetPredicate((w) => w is FamilySectionScreen && w.section == s);

  testWidgets('activity: see all and a message open the chat, a chore opens '
      'the tasks', (tester) async {
    await pump(tester);
    final chat = find.byType(FamilyChatScreen);
    await opensPage(tester, key('family-activity-all'), chat);
    await opensPage(tester, find.text('سارة: وصلت البيت'), chat);
    await opensPage(
      tester,
      find.textContaining('الغرفة'),
      section(FamilySection.tasks),
    );
    await unmount(tester);
  });

  testWidgets('what needs the family: requests, votes and chores', (
    tester,
  ) async {
    await pump(tester);
    await opensPage(
      tester,
      key('needs-requests'),
      find.byType(FamilyChatScreen),
    );
    await opensPage(tester, key('needs-votes'), find.byType(FamilyCouncilCard));
    await opensPage(tester, key('needs-chores'), section(FamilySection.tasks));
    await unmount(tester);
  });

  testWidgets('each card place opens its own card', (tester) async {
    await pump(tester);
    for (final (place, card) in <(String, Type)>[
      ('stock', FamilyStockCard),
      ('presence', FamilyPresenceCard),
      ('links', FamilyHomeLinksCard),
      ('custody', FamilyCustodyCard),
      ('council', FamilyCouncilCard),
      ('staff', StaffCard),
    ]) {
      // A card may draw nothing of its own with empty data; its page is what
      // the tap has to open.
      await opensPage(
        tester,
        key('place-$place'),
        find.byType(card, skipOffstage: false),
      );
    }
    await unmount(tester);
  });

  testWidgets('the places that leave the tab open the right screen', (
    tester,
  ) async {
    await pump(tester);
    for (final k in <String>[
      'medicines',
      'budget',
      'savings',
      'achievements',
      'tasbiha',
    ]) {
      await tester.tap(key('place-$k'));
      await tester.pump();
    }
    expect(opened, <String>[
      ZadWorld.ph.name,
      ZadWorld.budget.name,
      'savings',
      'achievements',
      'tasbiha',
    ]);
    await unmount(tester);
  });

  testWidgets('the report reads this family and says when it fails', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(key('place-report'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(scores.asked, <String>['f1']);
    expect(find.text(l.profileExportFailed), findsOneWidget);
    await unmount(tester);
  });
}
