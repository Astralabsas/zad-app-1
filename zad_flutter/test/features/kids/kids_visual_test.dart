// E25, batch B6: pictures on the kids' home and dialogs, the PIN, the garden's
// dialogs, Telegram binding, the start screens, the gate's wait and the games'
// titles — on a 360x640 phone with large text and reduced motion: no overflow,
// nothing left moving, and fields keep their focus when the keyboard comes up.

import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:zad/app/auth_gate.dart';
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/components/zad_art_loading.dart';
import 'package:zad/core/design/components/zad_hero_dialog.dart';
import 'package:zad/core/design/components/zad_idle_motion.dart';
import 'package:zad/core/design/components/zad_sheet_hero.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/kids/presentation/kids_home.dart';
import 'package:zad/features/kids/presentation/pin_prompt_dialog.dart';
import 'package:zad/features/onboarding/application/first_steps_controller.dart';
import 'package:zad/features/onboarding/presentation/first_steps_screen.dart';
import 'package:zad/features/onboarding/presentation/introduce_yourself_screen.dart';
import 'package:zad/features/tasbiha/presentation/tasbiha_dialogs.dart';
import 'package:zad/features/telegram/data/telegram_link.dart';
import 'package:zad/features/telegram/presentation/telegram_binding.dart';
import 'package:zad/shared/auth/application/session_controller.dart';
import 'package:zad/shared/brain/application/memory_controller.dart';
import 'package:zad/shared/brain/data/memory_repository.dart';
import 'package:zad/shared/budget/application/budget_controller.dart';
import 'package:zad/shared/companion/presentation/game_title.dart';
import 'package:zad/shared/companion/presentation/pet_run_game.dart';
import 'package:zad/shared/companion/presentation/zado_sort_game.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/application/family_life_controller.dart';
import 'package:zad/shared/family/data/family_repository.dart';
import 'package:zad/shared/family/data/seasonal_badges.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/market/application/market_gate_controller.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/navigation/zad_slots.dart';
import 'package:zad/shared/orb/presentation/companion_orb.dart';
import 'package:zad/shared/profile/application/profile_controller.dart';
import 'package:zad/shared/session/product_events.dart';
import 'package:zad/shared/tasbiha/application/tasbiha_controller.dart';
import 'package:zad/shared/tasbiha/domain/tasbiha.dart';
import 'package:zad/shared/transactions/application/transactions_controller.dart';

import '../../shared/companion/games_kit.dart';
import '../../support/fonts.dart';
import '../../support/quiet_household.dart';

class _Family extends FamilyController {
  new(this.view);

  final FamilyView view;

  @override
  FamilyView build() => view;

  @override
  Future<void> refresh() async {}
}

const FamilyView _kid = FamilyView(
  status: InFamily(
    Family(
      id: 'f1',
      inviteCode: 'ZAD-AAAA',
      members: <FamilyMember>[
        FamilyMember(
          id: 'm-kid',
          userId: 'kid',
          role: FamilyRole.child,
          alias: 'يويو',
          balance: 80,
          savingsGoal: 100,
          dailyLimit: 20,
        ),
      ],
    ),
  ),
  userId: 'kid',
);

class _Life extends FamilyLifeController {
  @override
  FamilyLifeView build() => const FamilyLifeView(isLoading: false);

  @override
  Future<void> refresh() async {}
}

class _Budget extends BudgetController {
  @override
  BudgetView build() => const BudgetView();
}

class _Garden extends TasbihaController {
  @override
  TasbihaView build() => const TasbihaView(isLoading: false);

  @override
  Future<void> load() async {}
}

class _Telegram implements TelegramLinkRemote {
  new({this.pending = false});

  final bool pending;

  @override
  Future<bool?> linkStatus() =>
      pending ? Completer<bool?>().future : Future<bool?>.value(false);

  @override
  Future<String?> generateBindingCode() async => 'ABCD2345';

  @override
  Future<void> unlink() async {}
}

class _Steps extends FirstStepsController {
  @override
  bool build() => true;
}

class _Transactions extends TransactionsController {
  @override
  TransactionsView build() => const TransactionsView();
}

class _Memory extends MemoryController {
  @override
  MemoryView build() =>
      const MemoryView(snapshot: MemorySnapshot(), hasFetched: true);

  @override
  Future<void> refresh() async {}
}

class _Profile extends ProfileController {
  @override
  ProfileView build() => const ProfileView(name: 'أمير');
}

class _Session extends SessionController {
  @override
  String? build() => 'user-1';
}

class _Checking extends MarketGateController {
  @override
  MarketGate build() => MarketGate.checking;
}

void main() {
  late Directory dir;
  late ZadLocalStore store;
  late Future<bool> Function(WidgetRef) savedAllowed;
  late Widget Function({ValueChanged<bool>? onLinked}) savedTelegram;
  late Widget Function() savedSignOut;

  setUp(() async {
    // Loops on, so that only reduced motion keeps things still.
    ZadIdleMotion.loops = true;
    dir = await Directory.systemTemp.createTemp('zad_kids_visual');
    Hive.init(dir.path);
    store = await ZadLocalStore.open();
    savedAllowed = ZadScreens.notificationsAllowed;
    savedTelegram = ZadSlots.telegramBindingSection;
    savedSignOut = ZadSlots.signOutAction;
    ZadScreens.notificationsAllowed = (_) async => false;
    ZadSlots.telegramBindingSection = ({onLinked}) =>
        TelegramBindingSection(onLinked: onLinked);
    ZadSlots.signOutAction = () => const SizedBox.shrink();
  });

  tearDown(() async {
    ZadIdleMotion.loops = false;
    ZadScreens.notificationsAllowed = savedAllowed;
    ZadSlots.telegramBindingSection = savedTelegram;
    ZadSlots.signOutAction = savedSignOut;
    await Hive.deleteFromDisk();
    await dir.delete(recursive: true);
  });

  Widget app(Widget home) => MaterialApp(
    theme: ZadTheme.light(),
    locale: const Locale('ar'),
    supportedLocales: ZadL10n.supportedLocales,
    localizationsDelegates: ZadL10n.localizationsDelegates,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        disableAnimations: true,
        textScaler: const TextScaler.linear(1.3),
      ),
      child: child!,
    ),
    home: home,
  );

  Future<void> phone(WidgetTester tester, Size size) async {
    await tester.runAsync(loadZadFonts);
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Future<void> pump(
    WidgetTester tester,
    Widget home, {
    List<Override> extra = const <Override>[],
    Size size = const Size(360, 640),
  }) async {
    await phone(tester, size);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          localStoreProvider.overrideWithValue(store),
          supabaseClientProvider.overrideWithValue(quietSupabase),
          budgetControllerProvider.overrideWith(_Budget.new),
          familyLifeControllerProvider.overrideWith(_Life.new),
          tasbihaControllerProvider.overrideWith(_Garden.new),
          mySeasonalBadgesProvider.overrideWith(
            (ref) async => const <SeasonalBadge>[],
          ),
          productEventsProvider.overrideWithValue(
            ProductEvents(send: (_) async {}, signedIn: () => false),
          ),
          ...extra,
        ],
        child: app(home),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> settled(WidgetTester tester) async {
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 2));
    expect(tester.hasRunningAnimations, isFalse);
  }

  Future<void> scrollThrough(WidgetTester tester, Finder scrollable) async {
    for (var i = 0; i < 10; i++) {
      await tester.drag(scrollable, const Offset(0, -300));
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull);
    }
    await settled(tester);
  }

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

  /// Types in [field], raises the keyboard and expects the focus and the text
  /// to survive it.
  Future<void> keepsFocus(WidgetTester tester, Finder field) async {
    await tester.ensureVisible(field);
    await tester.pumpAndSettle();
    await tester.tap(field);
    await tester.pump();
    await tester.enterText(field, '12');
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final editable = tester.widget<EditableText>(
      find.descendant(of: field, matching: find.byType(EditableText)),
    );
    expect(editable.focusNode.hasFocus, isTrue);
    expect(editable.controller.text, '12');
    expect(tester.testTextInput.isVisible, isTrue);
  }

  for (final child in <bool>[false, true]) {
    testWidgets('PIN dialog, child $child', (tester) async {
      await pump(
        tester,
        opener((context, _) => unawaited(showPinPrompt(context))),
        extra: <Override>[isChildRoleProvider.overrideWithValue(child)],
      );
      await tester.tap(find.text('open'));
      // The PIN dialog polls its delay on a timer, so it never "settles".
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(ZadHeroDialog), findsOneWidget);
      if (!child) await keepsFocus(tester, find.byType(TextField));
      await settled(tester);
    });
  }

  testWidgets('the picture heads a dialog on a tall screen', (tester) async {
    await pump(
      tester,
      opener((context, _) => unawaited(showPinPrompt(context))),
      extra: <Override>[isChildRoleProvider.overrideWithValue(false)],
      size: const Size(360, 800),
    );
    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(ZadHeroArt), findsOneWidget);
    await keepsFocus(tester, find.byType(TextField));
    await settled(tester);
  });

  const tree = GardenTree(id: 't', familyId: 'f1', userId: 'kid');
  final garden = <String, void Function(BuildContext, WidgetRef)>{
    'rename': (context, ref) => unawaited(
      showRenameTreeDialog(
        context,
        ref.read(tasbihaControllerProvider.notifier),
        tree,
      ),
    ),
    'plant': (context, ref) => unawaited(
      showCreateTreeDialog(
        context,
        ref.read(tasbihaControllerProvider.notifier),
      ),
    ),
    'challenge': (context, ref) =>
        unawaited(showCreateChallengeDialog(context, ref)),
  };

  for (final MapEntry(key: name, value: open) in garden.entries) {
    for (final height in <double>[640, 800]) {
      testWidgets('garden $name dialog at $height', (tester) async {
        await pump(tester, opener(open), size: Size(360, height));
        await tapOpen(tester);
        expect(find.byType(ZadHeroDialog), findsOneWidget);
        await keepsFocus(tester, find.byType(TextField).first);
        await settled(tester);
      });
    }
  }

  Widget kidsHome() => Scaffold(body: KidsHome(onOpenFamily: () {}));

  Override family(FamilyView view) =>
      familyControllerProvider.overrideWith(() => _Family(view));

  testWidgets('kids home, still loading', (tester) async {
    await pump(
      tester,
      kidsHome(),
      extra: <Override>[
        family(const FamilyView(status: NoFamily(), userId: 'kid')),
      ],
    );
    expect(find.byType(ZadArtLoading), findsOneWidget);
    await settled(tester);
  });

  testWidgets('kids home, empty, with an earned badge held still', (
    tester,
  ) async {
    await pump(tester, kidsHome(), extra: <Override>[family(_kid)]);
    await tester.scrollUntilVisible(
      find.text('لا توجد رسائل بعد'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byType(ZadHeroArt), findsOneWidget);
    await scrollThrough(tester, find.byType(Scrollable).first);
  });

  testWidgets('the money request, with the keyboard', (tester) async {
    await pump(tester, kidsHome(), extra: <Override>[family(_kid)]);
    final ask = find.text('محتاج مصروف زيادة؟');
    await tester.ensureVisible(ask);
    await tester.pumpAndSettle();
    await tester.tap(ask);
    await tester.pumpAndSettle();
    expect(find.byType(ZadHeroDialog), findsOneWidget);
    await keepsFocus(tester, find.byType(TextField).last);
    await settled(tester);
  });

  testWidgets('the child picture and name, with the keyboard', (tester) async {
    await pump(tester, kidsHome(), extra: <Override>[family(_kid)]);
    await tester.tap(find.byType(KidAvatar).first);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    await keepsFocus(tester, find.byType(TextField));
    await settled(tester);
  });

  Override telegram({bool pending = false}) =>
      telegramLinkRemoteProvider.overrideWithValue(_Telegram(pending: pending));

  for (final pending in <bool>[true, false]) {
    for (final (name, open) in <(String, Future<void> Function(BuildContext))>[
      ('bot', showTelegramBotSheet),
      ('prompt', showTelegramLinkPromptSheet),
    ]) {
      testWidgets('telegram $name sheet, loading $pending', (tester) async {
        await pump(
          tester,
          opener((context, _) => unawaited(open(context))),
          extra: <Override>[telegram(pending: pending)],
        );
        await tapOpen(tester);
        expect(find.byType(ZadSheetHero), findsOneWidget);
        expect(
          find.byType(ZadArtLoading),
          pending ? findsOneWidget : findsNothing,
        );
        expect(find.byType(CircularProgressIndicator), findsNothing);
        await scrollThrough(tester, find.byType(SingleChildScrollView).last);
      });
    }
  }

  testWidgets('the telegram banner holds still', (tester) async {
    await pump(
      tester,
      Scaffold(
        body: ListView(
          children: <Widget>[
            TelegramLinkBanner(onLink: () {}, onSnooze: () {}),
          ],
        ),
      ),
    );
    await settled(tester);
  });

  testWidgets('first steps', (tester) async {
    await pump(
      tester,
      const FirstStepsScreen(),
      extra: <Override>[
        telegram(),
        firstStepsControllerProvider.overrideWith(_Steps.new),
        transactionsControllerProvider.overrideWith(_Transactions.new),
      ],
    );
    expect(find.byType(ZadSheetHero), findsOneWidget);
    await scrollThrough(tester, find.byType(Scrollable).first);
  });

  testWidgets('introduce yourself, with the keyboard', (tester) async {
    await pump(
      tester,
      const IntroduceYourselfScreen(),
      extra: <Override>[
        memoryControllerProvider.overrideWith(_Memory.new),
        profileControllerProvider.overrideWith(_Profile.new),
      ],
    );
    expect(find.byType(ZadSheetHero), findsOneWidget);
    await keepsFocus(tester, find.byType(TextField));
    await scrollThrough(tester, find.byType(Scrollable).first);
  });

  testWidgets('the gate waits with a picture', (tester) async {
    await pump(
      tester,
      const ZadAuthGate(),
      extra: <Override>[
        sessionControllerProvider.overrideWith(_Session.new),
        marketGateProvider.overrideWith(_Checking.new),
      ],
    );
    expect(find.byType(ZadArtLoading), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await settled(tester);
  });

  for (final (name, game) in <(String, Widget)>[
    ('run', PetRunGame(name: 'زادو', rng: math.Random(3))),
    ('sort', ZadoSortGame(rng: math.Random(3))),
  ]) {
    testWidgets('the $name game has its picture in the bar', (tester) async {
      await phone(tester, const Size(360, 640));
      // In memory: a game's late writes would hold a file box open.
      final box = (await tester.runAsync(
        () => Hive.openBox<String>('game_$name', bytes: Uint8List(0)),
      ))!;
      // A memory box cannot be deleted: closed before the suite's tear down.
      addTearDown(box.close);
      final c = (await tester.runAsync(
        () => GamesWorld().container(box: box),
      ))!;
      await tester.pumpWidget(
        UncontrolledProviderScope(container: c, child: app(game)),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(GameTitle), findsOneWidget);
      // One Zado at most, and no ad before or during play.
      expect(find.byType(CompanionOrb).evaluate().length, lessThan(2));
      await settled(tester);
    });
  }
}
