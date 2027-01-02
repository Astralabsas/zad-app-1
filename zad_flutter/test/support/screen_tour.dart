// The walk over the app's screens that the emulator check photographs
// (integration_test/visual_check_test.dart). No server: the shell harness's
// offline world plus the fixtures below — a family of two, a small pantry and
// one chef answer — so the people screens have names to draw. Those are test
// data, not the app's.
//
// A thrown build error, an overflow or a failed tap is recorded as a finding
// and the walk goes on.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:video_player/video_player.dart';
import 'package:zad/app/shell/four_tab_map.dart';
import 'package:zad/app/shell/four_tab_shell.dart';
import 'package:zad/app/zad_shell.dart';
import 'package:zad/core/design/components/zad_auth_surfaces.dart';
import 'package:zad/core/design/components/zad_card.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/app_language.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/home/data/home_plan_remote.dart';
import 'package:zad/features/home/presentation/all_sections_screen.dart';
import 'package:zad/features/home/presentation/home_needs.dart';
import 'package:zad/features/home/presentation/home_screen.dart';
import 'package:zad/features/onboarding/presentation/intro_screen.dart';
import 'package:zad/features/recipes/application/chef_picks_providers.dart';
import 'package:zad/features/recipes/application/recipes_controller.dart';
import 'package:zad/features/recipes/domain/recipe.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/companion/presentation/companion_pet.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/application/family_life_controller.dart';
import 'package:zad/shared/family/application/member_scores_provider.dart';
import 'package:zad/shared/family/data/council_remote.dart';
import 'package:zad/shared/family/data/custody_remote.dart';
import 'package:zad/shared/family/data/family_repository.dart';
import 'package:zad/shared/family/data/member_traits_remote.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/family/domain/family_life.dart';
import 'package:zad/shared/family/domain/member_score.dart';
import 'package:zad/shared/family/presentation/member_traits_card.dart';
import 'package:zad/shared/inventory/application/pantry_controller.dart';
import 'package:zad/shared/inventory/domain/inventory_item.dart';
import 'package:zad/shared/inventory/domain/shortage.dart';
import 'package:zad/shared/navigation/destinations.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/onboarding/presentation/explainer_video.dart';
import 'package:zad/shared/scan/data/receipt_bank_door.dart';
import 'package:zad/shared/scan/data/receipt_scanner.dart';
import 'package:zad/shared/seasons/season_wash.dart';
import 'package:zad/shared/worlds/application/world_views.dart';
import 'package:zad/shared/worlds/zad_world.dart';

import 'fake_council_remote.dart';
import 'fake_custody_remote.dart';
import 'fake_member_traits_remote.dart';
import 'fake_receipt_bank_door.dart';
import 'fake_receipt_scanner.dart';
import 'shell_harness.dart';

final RegExp _arabic = RegExp(r'[\u0621-\u064A]');

/// What the fixtures below are called, longest first.
final RegExp _fixtureText = RegExp(
  'عندك بيض وطماطم وعدس — ابدأ بالشكشوكة|مكرونة بالصلصة|اعمل الصلصة|'
  'قطّع الطماطم|ضيف البيض|طماطم|شكشوكة|مكرونة|شوّحها|مهمة|سارة|بابا|جبنة|'
  // The last one is the language list, where each language names itself.
  'اسلق|قلّب|قدّم|بيض|عدس|نور|رز|العربية',
);

class _Family extends FamilyController {
  new(this.initial);
  final FamilyView initial;
  @override
  FamilyView build() => initial;
  @override
  Future<void> refresh() async {}
}

class _Life extends FamilyLifeController {
  @override
  FamilyLifeView build() => FamilyLifeView(
    isLoading: false,
    // The profile counts these, so they match the done/total in [_fakeScores].
    chores: <Chore>[
      for (var i = 0; i < 4; i++)
        Chore(id: 'm1-$i', assignedTo: 'm1', title: 'مهمة', isCompleted: i < 3),
      for (var i = 0; i < 2; i++)
        Chore(id: 'm2-$i', assignedTo: 'm2', title: 'مهمة', isCompleted: i < 1),
    ],
  );
  @override
  Future<void> refresh() async {}
}

class _Kitchen extends PantryController {
  new(this.items);
  final List<InventoryItem> items;
  @override
  PantryView build() => PantryView(
    items: items,
    shortages: shortagesIn(items, today: DateTime.utc(2026, 9, 20)),
  );
  @override
  Future<void> refresh({bool force = false}) async {}
}

class _Chef extends RecipesController {
  new(this.initial);
  final RecipesView initial;
  @override
  RecipesView build() => initial;
  @override
  Future<void> ask({bool fresh = false, bool week = false}) async {}
  @override
  Future<void> rate(Recipe recipe, {required bool liked}) async {}
}

const Family _fakeFamily = Family(
  id: 'f1',
  inviteCode: 'ZAD-1A2B3C4D5E',
  members: <FamilyMember>[
    FamilyMember(
      id: 'm1',
      userId: 'user-1',
      role: FamilyRole.admin,
      alias: 'بابا',
    ),
    FamilyMember(
      id: 'm2',
      userId: 'kid',
      role: FamilyRole.child,
      alias: 'سارة',
    ),
  ],
);

const FamilyMemberScores _fakeScores = FamilyMemberScores(<String, MemberScore>{
  'm1': MemberScore(
    percent: 72,
    chores: 0.75,
    goal: 0.5,
    tasbiha: 0.8,
    done: 3,
    total: 4,
    trees: 2,
  ),
  'm2': MemberScore(
    percent: 58,
    chores: 0.5,
    tasbiha: 0.7,
    done: 1,
    total: 2,
    trees: 1,
    invitedByName: 'بابا',
  ),
});

Map<String, dynamic> _fakeRoster(DateTime now) => <String, dynamic>{
  'ok': true,
  'members': <Map<String, dynamic>>[
    <String, dynamic>{
      'id': 'm1',
      'user_id': 'user-1',
      'name': 'بابا',
      'is_me': true,
      'kind': 'adult',
      'role': 'admin',
      'last_seen_at': now
          .subtract(const Duration(seconds: 30))
          .toIso8601String(),
      'open_tasks': 3,
    },
    <String, dynamic>{
      'id': 'm2',
      'user_id': 'kid',
      'name': 'سارة',
      'is_me': false,
      'kind': 'child',
      'role': 'child',
      'last_seen_at': now.subtract(const Duration(hours: 2)).toIso8601String(),
      'missed_doses': 1,
      'open_tasks': 2,
    },
  ],
};

/// The tour's custody view: this home manages one child with a hand-over
/// offered to it.
final Custody _fakeCustody = (
  canManage: true,
  canMessage: false,
  links: <Named>[(id: 'l1', name: 'نور')],
  myChildren: <Named>[],
  children: <CustodyChild>[tourCustodyChild()],
);

InventoryItem _stock(String name, double qty) =>
    InventoryItem(id: name, userId: 'user-1', itemName: name, quantity: qty);

final List<InventoryItem> _pantry = <InventoryItem>[
  _stock('بيض', 6),
  _stock('طماطم', 3),
  _stock('عدس', 1),
  _stock('رز', 0),
];

ChefSuggestions _chefAnswer(DateTime at) => ChefSuggestions(
  text: 'عندك بيض وطماطم وعدس — ابدأ بالشكشوكة.',
  fetchedAt: at,
  pantrySignature: pantrySignature(_pantry),
  recipes: const <Recipe>[
    Recipe(
      name: 'شكشوكة',
      prepMinutes: 15,
      costEstimate: 20,
      used: <String>['بيض', 'طماطم'],
      steps: <String>['قطّع الطماطم', 'شوّحها', 'ضيف البيض', 'قدّم'],
      fromInventory: true,
    ),
    Recipe(
      name: 'مكرونة بالصلصة',
      missing: <String>['مكرونة', 'جبنة'],
      steps: <String>['اسلق', 'اعمل الصلصة', 'قلّب', 'قدّم'],
    ),
  ],
);

/// The tour's family roster, as the server's door would answer it. Also the
/// journeys' (test/support/journeys.dart).
Override tourRosterOverride(ShellHarness harness) => worldRpcProvider
    .overrideWithValue((fn, params) async => _fakeRoster(harness.now));

/// The tour's family of two, with their scores.
List<Override> get tourFamilyOverrides => <Override>[
  familyControllerProvider.overrideWith(
    () => _Family(
      const FamilyView(status: InFamily(_fakeFamily), userId: 'user-1'),
    ),
  ),
  familyLifeControllerProvider.overrideWith(_Life.new),
  familyMemberScoresProvider.overrideWith((_) async => _fakeScores),
];

/// The tour's pantry, which [tourChefOverride]'s answer was asked about.
Override get tourKitchenOverride =>
    pantryControllerProvider.overrideWith(() => _Kitchen(_pantry));

/// The tour's one chef answer, already on the page.
Override tourChefOverride(ShellHarness harness) =>
    recipesControllerProvider.overrideWith(
      () => _Chef(RecipesView(suggestions: _chefAnswer(harness.now))),
    );

/// The app's frame around [home], Arabic unless [locale] says otherwise.
Widget tourApp(
  ProviderContainer container,
  Widget home, {
  Locale locale = const Locale('ar'),
}) => UncontrolledProviderScope(
  container: container,
  child: RepaintBoundary(
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ZadTheme.light(),
      locale: locale,
      supportedLocales: ZadL10n.supportedLocales,
      localizationsDelegates: const <LocalizationsDelegate<Object>>[
        ZadL10n.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) =>
          SeasonWash(child: child ?? const SizedBox.shrink()),
      home: home,
    ),
  ),
);

/// Walks the screens, handing each one to [capture] under an ASCII name.
class ScreenTour {
  /// [capture] saves what is on screen now.
  new(
    this.tester,
    this.harness,
    this.capture, {
    this.locale = const Locale('ar'),
  });

  final WidgetTester tester;

  /// The language walked.
  final Locale locale;

  /// In another language: every Arabic text still drawn, and the first screen
  /// it was seen on. The fixtures' own names are not counted.
  final Map<String, String> arabicLeft = <String, String>{};

  late final ZadL10n _l = lookupZadL10n(locale);
  String? get _appLanguage => switch (locale.languageCode) {
    'en' => AppLanguage.english.name,
    'tr' => AppLanguage.turkish.name,
    _ => null,
  };
  final ShellHarness harness;
  final Future<void> Function(String name) capture;

  /// What went wrong, one line each, led by the screen it happened on.
  final Set<String> findings = <String>{};

  /// The screens asked for, in order.
  final List<String> visited = <String>[];

  String _step = 'start';
  int _shots = 0;

  Future<void> _settle([int frames = 8]) async {
    // Never pumpAndSettle: the scenes loop for ever.
    for (var i = 0; i < frames; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
  }

  void _find(Object what) => findings.add('$_step: $what');

  void _onError(FlutterErrorDetails details) {
    final first = details.exceptionAsString().split('\n').first;
    // The widget's source line, when the framework knows it.
    final where = RegExp(r'lib/[\w/]+\.dart:\d+')
        .firstMatch(details.toString())
        ?.group(0);
    _find(where == null ? first : '$first [$where]');
  }

  Future<void> _shot(String name) async {
    final label = '${(_shots++).toString().padLeft(3, '0')}_$name';
    await _settle();
    if (locale.languageCode != 'ar') _collectArabic();
    try {
      await capture(label);
    } on Object catch (e) {
      _find('capture $label failed: $e');
    }
  }

  void _collectArabic() {
    for (final element in find.byType(RichText).evaluate()) {
      final text = (element.widget as RichText).text.toPlainText().trim();
      final own = text.replaceAll(_fixtureText, '');
      if (_arabic.hasMatch(own)) arabicLeft.putIfAbsent(text, () => _step);
    }
  }

  /// The tallest vertical scrollable of the page on top, if it can move.
  ScrollableState? _scrollable() {
    ScrollableState? best;
    for (final element in find.byType(Scrollable).evaluate()) {
      if (!(ModalRoute.of(element)?.isCurrent ?? true)) continue;
      final state = (element as StatefulElement).state as ScrollableState;
      final p = state.position;
      if (p.axis != Axis.vertical || !p.hasContentDimensions) continue;
      if (p.maxScrollExtent <= p.pixels + 1) continue;
      if (best == null ||
          p.viewportDimension > best.position.viewportDimension) {
        best = state;
      }
    }
    return best;
  }

  /// The page as it opened, then up to [pages] screenfuls further down.
  Future<void> _page(String name, {int pages = 2}) async {
    await _shot(name);
    for (var i = 1; i <= pages; i++) {
      final state = _scrollable();
      if (state == null) return;
      final p = state.position;
      // A jump, not a drag: floating things in the middle of the screen
      // would swallow the drag.
      p.jumpTo(
        (p.pixels + p.viewportDimension * 0.75).clamp(0.0, p.maxScrollExtent),
      );
      await _shot('${name}_scroll$i');
    }
  }

  BuildContext get _shell => tester.element(find.byType(ZadShell).first);

  /// The shell's element is the ref too (a ConsumerStatefulElement).
  WidgetRef get _shellRef => _shell as WidgetRef;

  /// A page of its own over the shell, the way the app's sheets sit on it.
  Future<void> _pushPage(Widget page) => Navigator.of(_shell).push<void>(
    MaterialPageRoute<void>(
      builder: (_) => Scaffold(
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(ZadSpacing.md),
            child: page,
          ),
        ),
      ),
    ),
  );

  Future<void> _home() async {
    // The drawer is not a route: popping to the first route leaves it open.
    for (final element
        in find.byType(Scaffold, skipOffstage: false).evaluate()) {
      final scaffold = (element as StatefulElement).state as ScaffoldState;
      if (scaffold.isDrawerOpen) scaffold.closeDrawer();
    }
    try {
      Navigator.of(
        tester.element(find.byType(ZadShell, skipOffstage: false).first),
      ).popUntil((route) => route.isFirst);
    } on Object catch (e) {
      _find('could not go back: $e');
    }
    await _settle(4);
  }

  /// Opens a page over the shell, photographs it and comes back.
  Future<void> _visit(
    String name,
    FutureOr<void> Function() open, {
    int pages = 2,
    Future<void> Function()? then,
  }) async {
    _step = name;
    visited.add(name);
    try {
      final opened = open();
      if (opened is Future<void>) {
        // The future ends when the page is closed: do not wait for it.
        unawaited(opened.catchError(_find));
      }
      await _settle(4);
      await _page(name, pages: pages);
      if (then != null) await then();
    } on Object catch (e) {
      _find(e.toString().split('\n').first);
    }
    await _home();
  }

  /// Taps [finder] if it is on screen; says so when it is not.
  Future<bool> _tap(Finder finder, String what) async {
    if (finder.evaluate().isEmpty) {
      _find('not on screen: $what');
      return false;
    }
    try {
      await tester.ensureVisible(finder.first);
      await _settle(2);
      await tester.tap(finder.first, warnIfMissed: false);
      await _settle(4);
      return true;
    } on Object catch (e) {
      _find('tap $what: ${e.toString().split('\n').first}');
      return false;
    }
  }

  /// Closes a first-run sheet or tour card if one is open.
  Future<void> _dismissOverlays() async {
    for (var i = 0; i < 4; i++) {
      await _settle(3);
      final close = <Finder>[
        find.text(_l.commonNotNow),
        find.text(_l.tourSkip),
        find.text(_l.commonOk),
      ].where((f) => f.evaluate().isNotEmpty);
      if (close.isEmpty) return;
      await tester.tap(close.first.first, warnIfMissed: false);
    }
  }

  /// The whole walk; [familyOnly] skips to the family pages (widget test).
  Future<void> run({bool familyOnly = false}) async {
    // Text built without a context reads the chosen language, not the frame's.
    if (_appLanguage case final language?) {
      await harness.deviceBox.put('app_language', language);
    }
    final root = harness.container(
      'user-1',
      extra: [tourRosterOverride(harness)],
    );
    // The family, pantry and chef sit on a child: the harness already
    // overrides some of them on the root.
    final container = ProviderContainer(
      parent: root,
      overrides: [
        ...tourFamilyOverrides,
        tourKitchenOverride,
        // A provider on the root cannot see this child's pantry.
        homeNeedsProvider.overrideWithValue(const <String>['رز']),
        // The plan is in the family's own words: only the Arabic tour has some.
        if (locale.languageCode == 'ar')
          homePlanProvider.overrideWith(
            (_) async => const HomePlan(
              attention: <String>['دوا ماما محتاج حد تاني دلوقتي، ومايتأجلش'],
              left: <String>['يتشتري: لبن وعيش وجبنة وزبادي وبيض'],
              set: <String>['«توصيل ماما» الساعة 5:00 م'],
              done: <String>['اتدفع النهارده 140 جنيه: مية'],
              doneCount: 3,
              money: 'معاك كاش 460 جنيه بعد اللي اتدفع.',
              more: 2,
            ),
          ),
        tourChefOverride(harness),
        chefPicksProvider.overrideWithValue(const []),
        adsAllowedProvider.overrideWithValue(false),
        councilRemoteProvider.overrideWithValue(
          FakeCouncilRemote(tourCouncil()),
        ),
        custodyRemoteProvider.overrideWithValue(
          FakeCustodyRemote(_fakeCustody),
        ),
        memberTraitsRemoteProvider.overrideWithValue(
          FakeMemberTraitsRemote(tourOwnTraits()),
        ),
        receiptScannerProvider.overrideWithValue(FakeReceiptScanner()),
        receiptBankDoorProvider.overrideWithValue(FakeReceiptBankDoor()),
      ],
    );
    final previous = FlutterError.onError;
    FlutterError.onError = _onError;
    try {
      if (familyOnly) {
        await tester.pumpWidget(
          tourApp(container, const ZadShell(), locale: locale),
        );
        await _settle();
        await _dismissOverlays();
      } else {
        await _welcome(container);
        await _tabs(container);
        await _pages();
      }
      await _familyPages();
      _step = 'unmount';
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 10));
    } finally {
      FlutterError.onError = previous;
      container.dispose();
      root.dispose();
    }
  }

  Future<void> _welcome(ProviderContainer container) async {
    _step = 'welcome';
    visited.add('welcome');
    await tester.pumpWidget(
      tourApp(container, const IntroScreen(), locale: locale),
    );
    await _shot('welcome_1');
    for (var page = 2; page <= 4; page++) {
      final next = find.byType(ZadPrimaryButton);
      if (next.evaluate().isEmpty) break;
      await tester.tap(next.first, warnIfMissed: false);
      await _shot('welcome_$page');
    }
  }

  ZadFourTabBar get _bar =>
      tester.widget<ZadFourTabBar>(find.byType(ZadFourTabBar));

  HomeScreen get _homeScreen =>
      tester.widget<HomeScreen>(find.byType(HomeScreen, skipOffstage: false));

  Future<void> _tabs(ProviderContainer container) async {
    _step = 'first_run';
    await tester.pumpWidget(
      tourApp(container, const ZadShell(), locale: locale),
    );
    await _settle();
    await _shot('first_run');
    await _dismissOverlays();

    for (final (tab, name) in <(ZadNavDestination, String)>[
      (ZadNavDestination.home, 'home'),
      (ZadNavDestination.money, 'money'),
      (ZadNavDestination.inventory, 'house'),
      (ZadNavDestination.family, 'family'),
    ]) {
      _step = name;
      visited.add(name);
      try {
        _bar.onNavigate(tab);
        await _dismissOverlays();
        await _page(name, pages: 4);
      } on Object catch (e) {
        _find(e.toString().split('\n').first);
      }
      await _home();
    }

    _step = 'drawer';
    try {
      _bar.onNavigate(ZadNavDestination.home);
      await _settle();
      tester
          .state<ScaffoldState>(
            find
                .descendant(
                  of: find.byType(ZadShell),
                  matching: find.byType(Scaffold),
                )
                .first,
          )
          .openDrawer();
      visited.add('drawer');
      await _page('drawer', pages: 1);
    } on Object catch (e) {
      _find(e.toString().split('\n').first);
    }
    await _home();

    // The mic in the bar. The camera is left alone: it asks Android for a
    // permission, and the system dialog is outside the test's reach.
    await _visit('voice_sheet', _homeScreen.onOpenVoice!, pages: 0);
  }

  Future<void> screen(
    String name,
    OpenScreen? Function() open, {
    int pages = 2,
  }) => _visit(name, () => open()!(_shell), pages: pages);

  Future<void> _pages() async {
    await _visit('all_sections', () => showAllSectionsScreen(_shell), pages: 3);
    await screen('notifications', () => ZadScreens.showNotificationCenter);
    await screen('profile', () => ZadScreens.showProfileScreen, pages: 5);
    await screen('settings', () => ZadScreens.showSettingsScreen, pages: 4);
    await screen('regional', () => ZadScreens.showRegionalSheet);
    await screen('help', () => ZadScreens.showHelpSupportScreen);
    await screen('terms', () => ZadScreens.showTermsScreen, pages: 1);
    await _visit(
      'explainer_video',
      () => showExplainerVideo(_shell),
      pages: 1,
      then: () async {
        final failed = find.text(_l.tourVideoFailed);
        if (failed.evaluate().isNotEmpty ||
            find.byType(VideoPlayer).evaluate().isEmpty) {
          _find('the explainer video did not play');
        }
      },
    );
    await screen('telegram', () => ZadScreens.showTelegramBotSheet, pages: 1);

    await screen('brain_hub', () => ZadScreens.showBrainHub, pages: 4);
    await screen('memory', () => ZadScreens.showMemoryScreen);
    await screen('knowledge_map', () => ZadScreens.showKnowledgeMap);
    // The memory page's own traits card, as a page of its own.
    await _visit(
      'what_zad_knows',
      () => _pushPage(const ZadCard(child: MemberTraitsCard(memberId: null))),
      pages: 1,
    );
    await screen('agent_log', () => ZadScreens.showAgentActionLog, pages: 1);
    await screen('brain_health', () => ZadScreens.showBrainHealth, pages: 1);
    await screen('chat', () => ZadScreens.worldScreen(ZadWorld.chat), pages: 1);

    for (var tab = 0; tab < 3; tab++) {
      await _visit(
        'finances_tab$tab',
        () => ZadScreens.showFinancesScreen(_shell, initialTab: tab),
      );
    }
    await screen('transactions', () => ZadScreens.worldScreen(ZadWorld.tx));
    await screen('subscriptions', () => ZadScreens.showSubscriptionsScreen);
    await screen('savings', () => ZadScreens.showFamilySavingsScreen);
    await screen('statement', () => ZadScreens.showStatementImportScreen);
    await _visit(
      'receipt_scan',
      () => ZadScreens.showReceiptScanSheet(_shell, _shellRef),
      pages: 1,
    );
    await screen(
      'add_transaction',
      () => ZadScreens.showAddTransactionSheet,
      pages: 1,
    );
    await screen(
      'quick_expense',
      () => ZadScreens.showQuickExpenseSheet,
      pages: 1,
    );
    await screen(
      'monthly_limit',
      () => ZadScreens.showMonthlyLimitSheet,
      pages: 1,
    );

    for (final section in HouseholdSection.values) {
      await _visit(
        section == HouseholdSection.recipes ? 'chef' : 'house_${section.name}',
        () => ZadScreens.showHouseholdSection(_shell, section),
        pages: section == HouseholdSection.recipes ? 3 : 2,
      );
    }
    await screen('add_pantry', () => ZadScreens.showAddPantrySheet, pages: 1);
    await screen(
      'add_shopping',
      () => ZadScreens.showAddShoppingSheet,
      pages: 1,
    );
    await _visit(
      'add_medicine',
      () => ZadScreens.showAddMedicineSheet(_shell),
      pages: 1,
    );

    await _visit(
      'paywall_monthly',
      () => ZadScreens.showPaywallScreen(_shell),
      pages: 3,
      then: () async {
        // The tour's account is in Egypt, which has no yearly choice.
        if (harness.country == 'EG') return;
        _step = 'paywall_yearly';
        visited.add('paywall_yearly');
        final period = find.byKey(
          const ValueKey<String>('billing-period'),
          skipOffstage: false,
        );
        // Back to the top, where the switch is.
        for (final element in find.byType(Scrollable).evaluate()) {
          final p =
              ((element as StatefulElement).state as ScrollableState).position;
          if (p.axis == Axis.vertical) p.jumpTo(0);
        }
        await _settle(4);
        final yearly = find.descendant(
          of: period,
          matching: find.text(_l.paywallPeriodYearly),
        );
        if (await _tap(yearly, 'the yearly switch')) {
          await _page('paywall_yearly', pages: 3);
        }
      },
    );

    await screen('offers', () => ZadScreens.showOffersScreen);
    await screen('my_places', () => ZadScreens.showMyPlaces);
    await screen('nearby', () => ZadScreens.showNearbyStores);
    await screen('prices', () => ZadScreens.showPricesScreen);

    await _games();
    await screen('companion_studio', () => ZadScreens.showCompanionStudio);
    await _visit('companion_care', () => showCompanionCareSheet(_shell));
    await screen('appointments', () => ZadScreens.showAppointmentsScreen);
    await screen('maintenance', () => ZadScreens.showMaintenanceScreen);
    await screen('documents', () => ZadScreens.showDocumentsScreen);
    await screen('tasbiha', () => ZadScreens.showTasbihaScreen);
    await screen('achievements', () => ZadScreens.showAchievementsScreen);
  }

  /// The hub, then every game's first screen.
  Future<void> _games() async {
    await screen('games_hub', () => ZadScreens.showGamesHub);
    // The cards below the fold are not built until scrolled to.
    final seen = <String>{};
    for (var i = 0; i < 8; i++) {
      String? next;
      await _visit(
        'games_pick$i',
        () => ZadScreens.showGamesHub(_shell),
        pages: 0,
        then: () async {
          for (var down = 0; down < 6 && next == null; down++) {
            for (final w in tester.allWidgets) {
              final key = w.key;
              if (key is ValueKey<String> &&
                  key.value.startsWith('game-card-') &&
                  !seen.contains(key.value)) {
                next = key.value;
                break;
              }
            }
            final state = _scrollable();
            if (next != null || state == null) break;
            final p = state.position;
            p.jumpTo(
              (p.pixels + p.viewportDimension * 0.5).clamp(
                0.0,
                p.maxScrollExtent,
              ),
            );
            await _settle(2);
          }
          final key = next;
          if (key == null) return;
          seen.add(key);
          _step = 'game_${key.substring('game-card-'.length)}';
          visited.add(_step);
          if (await _tap(
            // Built just under the fold counts as offstage until scrolled.
            find.byKey(ValueKey<String>(key), skipOffstage: false),
            _step,
          )) {
            await _shot(_step);
          }
        },
      );
      if (next == null) break;
    }
  }

  Future<void> _familyPages() async {
    Future<void> onFamily(String name, Finder open, {Finder? next}) async {
      _step = name;
      visited.add(name);
      try {
        _bar.onNavigate(ZadNavDestination.family);
        await _settle();
        for (final element in find.byType(Scrollable).evaluate()) {
          final p =
              ((element as StatefulElement).state as ScrollableState).position;
          if (p.axis == Axis.vertical && p.hasPixels) p.jumpTo(0);
        }
        await _settle(4);
        if (await _tap(open, name)) {
          await _page(name);
          if (next != null && await _tap(next, '$name second step')) {
            await _page('${name}_next');
          }
        }
      } on Object catch (e) {
        _find(e.toString().split('\n').first);
      }
      await _home();
    }

    // The list's rows sit under the fold on a phone: built, but offstage
    // until _tap scrolls to them.
    await onFamily(
      'family_chat',
      find.byKey(const ValueKey<String>('place-chat'), skipOffstage: false),
    );
    await onFamily(
      'member_admin',
      find.text('بابا'),
      next: find.byKey(const ValueKey<String>('profile-tab-1')),
    );
    await onFamily(
      'member_child',
      find.text('سارة'),
      next: find.byKey(const ValueKey<String>('profile-tab-2')),
    );
    await onFamily('family_add', find.text(_l.familyAddLabel));
    await onFamily(
      'family_members',
      find.byKey(const ValueKey<String>('place-members'), skipOffstage: false),
    );
  }
}
