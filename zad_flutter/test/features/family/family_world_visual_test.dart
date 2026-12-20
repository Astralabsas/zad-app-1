// E27a, the family home as one screen: scene, the people as stories, the
// lounge, the chat card and the section tiles — on a 360x640 phone with text
// at 130%, in kids mode and with the keyboard up in the chat. No overflow, no
// chips row, no chat on the home, and the add sheet holds the invite.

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
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/application/family_life_controller.dart';
import 'package:zad/shared/family/data/family_repository.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/family/domain/family_life.dart';
import 'package:zad/shared/navigation/zad_screens.dart';

import '../../support/fonts.dart';
import '../../support/quiet_household.dart';

class _Family extends FamilyController {
  @override
  FamilyView build() =>
      const FamilyView(status: InFamily(_family), userId: 'me');
  @override
  Future<void> refresh() async {}
}

class _Life extends FamilyLifeController {
  @override
  FamilyLifeView build() => _life;
  @override
  Future<void> refresh() async {}
  @override
  void setChatVisible({required bool visible}) {}
}

const Family _family = Family(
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
      alias: 'يوسف عبد الرحمن',
    ),
    FamilyMember(
      id: 'm4',
      userId: 'sara',
      role: FamilyRole.child,
      alias: 'سارة',
    ),
    FamilyMember(
      id: 'm5',
      userId: 'jeddo',
      role: FamilyRole.member,
      alias: 'جدو',
    ),
  ],
);

const FamilyLifeView _life = FamilyLifeView(
  isLoading: false,
  chores: <Chore>[
    Chore(id: 'c1', assignedTo: 'm3', title: 'يرتب أوضته'),
    Chore(id: 'c2', assignedTo: 'm4', title: 'يطلّع الزبالة'),
  ],
  groceries: <SharedGroceryItem>[SharedGroceryItem(id: 'g1', itemName: 'لبن')],
  messages: <FamilyMessage>[
    FamilyMessage(
      id: 'x1',
      senderId: 'm2',
      message: 'مين هيجيب العيش النهارده؟',
      type: FamilyMessageType.text,
    ),
  ],
);

void main() {
  late Directory dir;
  late ZadLocalStore store;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('zad_family_world_visual');
    Hive.init(dir.path);
    store = await ZadLocalStore.open();
    ZadScreens.worldScreen = (_) => (_) async {};
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    await dir.delete(recursive: true);
    ZadScreens.worldScreen = (_) => null;
  });

  Future<void> pump(
    WidgetTester tester,
    Widget home, {
    double keyboard = 0,
  }) async {
    await loadZadFonts();
    tester.view
      ..physicalSize = const Size(360, 640)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...quietOrbOverrides,
          familyControllerProvider.overrideWith(_Family.new),
          familyLifeControllerProvider.overrideWith(_Life.new),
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
              textScaler: const TextScaler.linear(1.3),
              viewInsets: EdgeInsets.only(bottom: keyboard),
            ),
            child: child!,
          ),
          home: home,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 51));
    await tester.pump(const Duration(seconds: 7));
  }

  testWidgets('the home: stories, chat card and tiles, nothing overflows', (
    tester,
  ) async {
    await pump(tester, const FamilyScreen());
    expect(find.byType(ChoiceChip), findsNothing, reason: 'no chips row');
    expect(find.byType(TextField), findsNothing, reason: 'no chat on the home');
    expect(find.text('بابا'), findsOneWidget);
    expect(find.text('إضافة', skipOffstage: false), findsOneWidget);
    for (final t in <String>[
      'chat',
      'tasks',
      'members',
      'groceries',
      'kids',
      'goals',
      'tasbiha',
    ]) {
      final row = find.byKey(ValueKey<String>('place-$t'));
      await tester.scrollUntilVisible(
        row,
        120,
        scrollable: find.byType(Scrollable).first,
      );
      expect(row, findsOneWidget);
    }
    expect(tester.takeException(), isNull);
    await unmount(tester);
  });

  testWidgets('kids mode: no money tiles', (tester) async {
    await pump(tester, const FamilyScreen(showFinancials: false));
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey<String>('place-groceries')),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    for (final t in <String>['kids', 'goals', 'tasbiha']) {
      expect(find.byKey(ValueKey<String>('place-$t')), findsNothing);
    }
    expect(tester.takeException(), isNull);
    await unmount(tester);
  });

  testWidgets('the chat page with the keyboard up keeps its header and field', (
    tester,
  ) async {
    await pump(tester, const FamilyChatScreen(), keyboard: 280);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('شات العيلة'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await unmount(tester);
  });
}
