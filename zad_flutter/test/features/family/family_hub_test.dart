// The family tab as one quiet column: every place stays reachable once, the
// send sheet goes through the family chat's own send and tells the truth
// when it fails, a child sees only what they saw before, and the page holds
// on a narrow phone at a large text size.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/family/presentation/family_chat_screen.dart';
import 'package:zad/features/family/presentation/family_screen.dart';
import 'package:zad/features/family/presentation/family_sections.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/application/family_life_controller.dart';
import 'package:zad/shared/family/data/family_repository.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/family/domain/family_life.dart';

import '../../support/quiet_household.dart';

class _Family extends FamilyController {
  new(this.view);
  final FamilyView view;
  final List<String> calls = <String>[];

  @override
  FamilyView build() => view;

  @override
  Future<void> refresh() async {}

  @override
  Future<bool> create({String? alias}) async {
    calls.add('create');
    return true;
  }
}

class _Life extends FamilyLifeController {
  final List<String> sent = <String>[];
  bool works = true;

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
    ],
    chores: <Chore>[
      const Chore(id: 'c1', assignedTo: 'm1', title: 'الطبق'),
      Chore(
        id: 'c2',
        assignedTo: 'm2',
        title: 'الغرفة',
        isCompleted: true,
        completedBy: 'kid',
        completedAt: DateTime.now().subtract(const Duration(hours: 1)),
      ),
    ],
  );

  @override
  Future<void> refresh() async {}

  @override
  Future<bool> send(
    String text, {
    FamilyMessageType type = FamilyMessageType.text,
    String? metadata,
  }) async {
    sent.add(text);
    return works;
  }
}

Family _family({FamilyRole mine = FamilyRole.admin}) => Family(
  id: 'f1',
  inviteCode: 'ZAD-1',
  members: <FamilyMember>[
    FamilyMember(id: 'm1', userId: 'me', role: mine, alias: 'بابا'),
    const FamilyMember(
      id: 'm2',
      userId: 'kid',
      role: FamilyRole.child,
      alias: 'سارة',
    ),
    const FamilyMember(
      id: 'm3',
      userId: 'mum',
      role: FamilyRole.member,
      alias: 'ماما',
    ),
  ],
);

void main() {
  late Directory dir;
  late ZadLocalStore store;
  late _Life life;
  late _Family family;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('zad_family_hub');
    Hive.init(dir.path);
    store = await ZadLocalStore.open();
    life = _Life();
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    await dir.delete(recursive: true);
  });

  Future<void> pump(
    WidgetTester tester, {
    FamilyStatus? status,
    bool showFinancials = true,
    FamilyRole mine = FamilyRole.admin,
    Size size = const Size(412, 915),
    double textScale = 1,
  }) async {
    family = _Family(
      FamilyView(
        status: status ?? InFamily(_family(mine: mine)),
        userId: 'me',
      ),
    );
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...quietOrbOverrides,
          familyControllerProvider.overrideWith(() => family),
          familyLifeControllerProvider.overrideWith(() => life),
          supabaseClientProvider.overrideWithValue(quietSupabase),
          localStoreProvider.overrideWithValue(store),
        ],
        child: MaterialApp(
          theme: ZadTheme.light(),
          locale: const Locale('ar'),
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              disableAnimations: true,
              textScaler: TextScaler.linear(textScale),
            ),
            child: child!,
          ),
          home: FamilyScreen(showFinancials: showFinancials),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }

  /// Realtime channels close on a 50s + 6s timer; let them finish.
  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 51));
    await tester.pump(const Duration(seconds: 7));
  }

  Finder row(String key) => find.byKey(ValueKey<String>('place-$key'));

  /// Scrolls the page's own list (the faces row scrolls sideways too).
  Future<void> reveal(WidgetTester tester, Finder target) =>
      tester.scrollUntilVisible(
        target,
        200,
        scrollable: find
            .descendant(
              of: find.byKey(const PageStorageKey<String>('family')),
              matching: find.byType(Scrollable),
            )
            .first,
      );

  testWidgets('every place is one row, and the section rows open their page', (
    tester,
  ) async {
    await pump(tester);
    for (final k in <String>[
      'chat',
      'tasks',
      'groceries',
      'members',
      'kids',
      'goals',
      'savings',
      'achievements',
      'tasbiha',
      'report',
      'staff',
    ]) {
      await reveal(tester, row(k));
      expect(row(k), findsOneWidget, reason: k);
    }
    for (final s in <(String, FamilySection)>[
      ('tasks', FamilySection.tasks),
      ('groceries', FamilySection.groceries),
      ('members', FamilySection.members),
      ('kids', FamilySection.kids),
      ('goals', FamilySection.goals),
    ]) {
      await reveal(tester, row(s.$1));
      await tester.tap(row(s.$1));
      await tester.pumpAndSettle();
      expect(
        find.byWidgetPredicate(
          (w) => w is FamilySectionScreen && w.section == s.$2,
        ),
        findsOneWidget,
        reason: s.$1,
      );
      Navigator.of(tester.element(find.byType(FamilySectionScreen))).pop();
      await tester.pumpAndSettle();
    }
    await tester.drag(
      find.byKey(const PageStorageKey<String>('family')),
      const Offset(0, 4000),
    );
    await tester.pumpAndSettle();
    await tester.tap(row('chat'));
    await tester.pumpAndSettle();
    expect(find.byType(FamilyChatScreen), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('what is happening shows messages and finished chores', (
    tester,
  ) async {
    await pump(tester);
    expect(find.byKey(const ValueKey<String>('family-activity')), findsOne);
    expect(find.text('سارة: وصلت البيت'), findsOneWidget);
    expect(find.textContaining('الغرفة'), findsOneWidget);
    // The open chore is something the family needs.
    expect(find.byKey(const ValueKey<String>('needs-chores')), findsOne);
    await unmount(tester);
  });

  testWidgets('sending to one member uses the chat send, and says it went', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.byKey(const ValueKey<String>('family-send')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('send-to-m2')));
    await tester.enterText(
      find.byKey(const ValueKey<String>('send-text')),
      'تعالي',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey<String>('send-go')));
    await tester.pumpAndSettle();

    expect(life.sent, <String>['@سارة تعالي']);
    expect(find.byKey(const ValueKey<String>('send-go')), findsNothing);
    expect(find.text(zadL10nArabic.familySendDone), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('a refused send keeps the words and says it did not go', (
    tester,
  ) async {
    life.works = false;
    await pump(tester);
    await tester.tap(find.byKey(const ValueKey<String>('family-send')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey<String>('send-text')),
      'للكل',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey<String>('send-go')));
    await tester.pumpAndSettle();

    expect(life.sent, <String>['للكل']);
    expect(find.byKey(const ValueKey<String>('send-failed')), findsOneWidget);
    expect(find.text(zadL10nArabic.familySendDone), findsNothing);
    expect(find.text('للكل'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('a child sees only the family rows, no money or controls', (
    tester,
  ) async {
    await pump(tester, mine: FamilyRole.child, showFinancials: false);
    for (final k in <String>['chat', 'tasks', 'groceries', 'members']) {
      await reveal(tester, row(k));
      expect(row(k), findsOneWidget, reason: k);
    }
    for (final k in <String>[
      'kids',
      'goals',
      'savings',
      'achievements',
      'tasbiha',
      'report',
      'staff',
      'budget',
      'presence',
      'links',
      'custody',
    ]) {
      expect(row(k), findsNothing, reason: k);
    }
    await unmount(tester);
  });

  testWidgets('a narrow phone at large text does not overflow', (tester) async {
    await pump(tester, size: const Size(360, 640), textScale: 1.3);
    await reveal(tester, row('report'));
    expect(tester.takeException(), isNull);
    await unmount(tester);
  });

  testWidgets('no family: Zado and two actions', (tester) async {
    await pump(tester, status: const NoFamily());
    await tester.tap(find.byKey(const ValueKey<String>('family-start')));
    await tester.pump();
    expect(family.calls, <String>['create']);
    await tester.tap(find.byKey(const ValueKey<String>('family-join')));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
