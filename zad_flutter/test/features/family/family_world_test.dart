// «العيلة» as a world: the state line from real data, the empty state with
// no family, the chat's docked composer, and (ZAD_SCREENS=1) the screenshots
//   ZAD_SCREENS=1 flutter test --update-goldens \
//     test/features/family/family_world_test.dart

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/family/presentation/family_screen.dart';
import 'package:zad/features/household/presentation/household_screen.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/application/family_life_controller.dart';
import 'package:zad/shared/family/data/family_repository.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/family/domain/family_life.dart';
import 'package:zad/shared/family/presentation/member_traits_prompt.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/navigation/zad_slots.dart';
import 'package:zad/shared/worlds/zad_world.dart';

import '../../support/fonts.dart';
import '../../support/quiet_household.dart';

class _Family extends FamilyController {
  new(this.initial);
  final FamilyView initial;
  @override
  FamilyView build() => initial;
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
}

Family _family() => const Family(
  id: 'f1',
  inviteCode: 'ZAD-1A2B3C4D5E',
  members: <FamilyMember>[
    FamilyMember(id: 'm1', userId: 'me', role: FamilyRole.admin, alias: 'بابا'),
    FamilyMember(
      id: 'm2',
      userId: 'mama',
      role: FamilyRole.member,
      alias: 'ماما',
    ),
    FamilyMember(
      id: 'm3',
      userId: 'yousef',
      role: FamilyRole.child,
      alias: 'يوسف',
    ),
    FamilyMember(
      id: 'm4',
      userId: 'sara',
      role: FamilyRole.child,
      alias: 'سارة',
    ),
  ],
);

FamilyLifeView _life() => const FamilyLifeView(
  isLoading: false,
  chores: <Chore>[
    Chore(id: 'c1', assignedTo: 'm3', title: 'يرتب أوضته', rewardAmount: 10),
    Chore(id: 'c2', assignedTo: 'm3', title: 'يطلّع الزبالة'),
    Chore(
      id: 'c3',
      assignedTo: 'm4',
      title: 'تذاكر الرياضيات',
      isCompleted: true,
    ),
    Chore(id: 'c4', assignedTo: 'm2', title: 'تشتري عيش وبيض'),
  ],
  messages: <FamilyMessage>[
    FamilyMessage(
      id: 'r1',
      senderId: 'yousef',
      message: 'محتاج مصروف للرحلة',
      type: FamilyMessageType.purchaseRequest,
      metadata: '{"amount":150,"status":"PENDING"}',
    ),
  ],
);

void main() {
  late Directory dir;
  late ZadLocalStore store;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('zad_family_world');
    Hive.init(dir.path);
    store = await ZadLocalStore.open();
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    await dir.delete(recursive: true);
    ZadScreens.worldScreen = (_) => null;
  });

  Future<void> pump(
    WidgetTester tester,
    Widget home,
    FamilyStatus status, {
    FamilyLifeView? life,
  }) async {
    await loadZadFonts();
    tester.view
      ..physicalSize = const Size(860, 1864)
      ..devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    ZadScreens.worldScreen = (w) => (_) async {};
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...quietOrbOverrides,
          familyControllerProvider.overrideWith(
            () => _Family(FamilyView(status: status, userId: 'me')),
          ),
          familyLifeControllerProvider.overrideWith(
            () => _Life(life ?? const FamilyLifeView(isLoading: false)),
          ),
          supabaseClientProvider.overrideWithValue(quietSupabase),
          localStoreProvider.overrideWithValue(store),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ZadTheme.light(),
          locale: const Locale('ar'),
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: home,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  test('the family world is registered with its colour, art and links', () {
    expect(ZadWorld.family.color, isNot(ZadWorld.appt.color));
    expect(ZadWorld.family.feeds, isNotEmpty);
  });

  testWidgets('no family: an empty state that offers to start or join', (
    tester,
  ) async {
    await pump(tester, const FamilyScreen(), const NoFamily());

    expect(find.text('أهلاً بك في عائلة زاد'), findsOneWidget);
    expect(find.text('ابدأ عيلتك وادعي حد'), findsOneWidget);
    expect(find.text('عندي كود دعوة'), findsOneWidget);
  });

  testWidgets('in a family: the state line counts members and what waits', (
    tester,
  ) async {
    await pump(
      tester,
      const FamilyScreen(),
      InFamily(_family()),
      life: _life(),
    );

    expect(find.text('عيلة بابا'), findsOneWidget);
    // 4 members, one money request waiting on the parent.
    expect(find.text('4 أفراد'), findsOneWidget);
    expect(find.text('طلب مصروف مستني قرارك'), findsOneWidget);
    // SOS is one tap away on the home; the people are stories, and the add
    // circle opens the one sheet that holds the invite, the share and join.
    expect(find.byTooltip('طوارئ'), findsOneWidget);
    for (final name in <String>['بابا', 'ماما', 'يوسف', 'سارة']) {
      expect(find.text(name), findsOneWidget);
    }
    await tester.ensureVisible(find.text('إضافة'));
    await tester.tap(find.text('إضافة'));
    await tester.pumpAndSettle();
    for (final t in <String>['دعوة', 'مشاركة', 'الانضمام للعائلة']) {
      expect(find.text(t), findsOneWidget);
    }
  });

  testWidgets('the trait question: never in kids mode, nor to a lone admin', (
    tester,
  ) async {
    await pump(tester, const FamilyScreen(), InFamily(_family()));
    expect(
      find.byType(TraitConsentPrompt, skipOffstage: false),
      findsNothing,
      reason: 'lone admin',
    );
    await pump(
      tester,
      const FamilyScreen(showFinancials: false),
      InFamily(_family()),
    );
    expect(
      find.byType(TraitConsentPrompt, skipOffstage: false),
      findsNothing,
      reason: 'kids mode',
    );
  });

  testWidgets("the trait question is on an adult member's family screen", (
    tester,
  ) async {
    final family = _family();
    await pump(
      tester,
      const FamilyScreen(),
      InFamily(
        Family(
          id: family.id,
          inviteCode: family.inviteCode,
          members: <FamilyMember>[
            ...family.members.skip(1),
            const FamilyMember(
              id: 'm9',
              userId: 'me',
              role: FamilyRole.member,
              alias: 'خالو',
            ),
          ],
        ),
      ),
    );
    expect(
      find.byType(TraitConsentPrompt, skipOffstage: false),
      findsOneWidget,
    );
  });

  testWidgets('360dp: SOS is 48dp beside the title, part of the page, over '
      'no text', (tester) async {
    await pump(
      tester,
      const FamilyScreen(),
      InFamily(_family()),
      life: _life(),
    );
    tester.view
      ..physicalSize = const Size(720, 1560)
      ..devicePixelRatio = 2;
    await tester.pumpAndSettle();

    Finder button() => find.ancestor(
      of: find.byIcon(ZadIcons.sos),
      matching: find.byType(IconButton),
    );
    final sos = tester.getRect(button());
    expect(sos.shortestSide, greaterThanOrEqualTo(48));
    expect(sos.bottom, lessThan(780 / 2), reason: 'on the first screen');
    for (final text in find.byType(Text).evaluate()) {
      final box = text.renderObject! as RenderBox;
      final rect = box.localToGlobal(Offset.zero) & box.size;
      expect(sos.overlaps(rect), isFalse, reason: (text.widget as Text).data);
    }
    // It leaves with the title: nothing floats over what is read next.
    await tester.drag(
      find.byKey(const PageStorageKey<String>('family')),
      const Offset(0, -500),
    );
    await tester.pumpAndSettle();
    expect(
      button().evaluate().isEmpty || tester.getRect(button()).top < sos.top,
      isTrue,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('the sections are tiles that open pages, not tabs', (
    tester,
  ) async {
    await pump(
      tester,
      const FamilyScreen(),
      InFamily(_family()),
      life: _life(),
    );
    expect(find.byType(ChoiceChip), findsNothing);
    final tasks = find.byKey(const ValueKey<String>('place-tasks'));
    await tester.scrollUntilVisible(
      tasks,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(tasks);
    await tester.pumpAndSettle();
    expect(find.text('تشتري عيش وبيض'), findsOneWidget);
  });

  testWidgets('a deep link to a section opens its page over the home', (
    tester,
  ) async {
    await pump(
      tester,
      const FamilyScreen(initialTab: 1),
      InFamily(_family()),
      life: _life(),
    );
    expect(find.text('تشتري عيش وبيض'), findsOneWidget);
  });

  testWidgets('a child sees no request count and no money tools', (
    tester,
  ) async {
    await pump(
      tester,
      const FamilyScreen(showFinancials: false),
      InFamily(_family()),
      life: _life(),
    );
    expect(find.text('4 أفراد'), findsOneWidget);
    expect(find.text('3 مهام قدامكم'), findsOneWidget);
    expect(find.text('كمان للعيلة'), findsNothing);
  });

  testWidgets('the chat card opens the chat, composer docked at the bottom', (
    tester,
  ) async {
    await pump(
      tester,
      const FamilyScreen(),
      InFamily(_family()),
      life: _life(),
    );
    expect(find.byType(TextField), findsNothing, reason: 'no chat on the home');
    final chat = find.byKey(const ValueKey<String>('place-chat'));
    await tester.scrollUntilVisible(
      chat,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(chat);
    await tester.pumpAndSettle();
    final field = find.byType(TextField);
    expect(field, findsOneWidget);
    final bottom = tester.getBottomLeft(field).dy;
    expect(
      bottom,
      greaterThan(tester.view.physicalSize.height / 2 * 0.8),
      reason: 'the composer is in the bottom of the screen',
    );
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 51));
    await tester.pump(const Duration(seconds: 7));
  });

  final shoot = Platform.environment['ZAD_SCREENS'] == '1';

  testWidgets('screenshot: the family world', (tester) async {
    await pump(
      tester,
      const FamilyScreen(),
      InFamily(_family()),
      life: _life(),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../../../build/screens/world_family.png'),
    );
  }, skip: !shoot);

  testWidgets('screenshot: the household switcher', (tester) async {
    ZadSlots.pantryView = ({shortagesFirst = false}) =>
        const Center(child: Text('المخزون'));
    ZadSlots.shoppingListView = () => const SizedBox();
    ZadSlots.pharmacyView = () => const SizedBox();
    ZadSlots.recipesView = () => const SizedBox();
    await pump(tester, const HouseholdScreen(), const NoFamily());
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../../../build/screens/world_household.png'),
    );
  }, skip: !shoot);
}
