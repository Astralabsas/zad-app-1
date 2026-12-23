// Renders the screens the owner reviews by eye to PNG files, with no emulator:
// the real widgets, the real Cairo/Inter fonts, a 360x800 phone at 3x.
// Run by .github/workflows/screens-png.yml with --update-goldens, which writes
// the PNGs to test/visual/out/. Never compared against anything — this is a
// camera, not a gate (it is skipped by a plain `flutter test`).
@Tags(['screens-png'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:zad/app/shell/four_tab_map.dart';
import 'package:zad/app/shell/four_tab_shell.dart';
import 'package:zad/app/zad_shell.dart';
import 'package:zad/core/design/components/zad_auth_surfaces.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/features/brain/application/knowledge_map_controller.dart';
import 'package:zad/features/brain/data/brain_lab_remote.dart';
import 'package:zad/features/brain/data/brain_week_remote.dart';
import 'package:zad/features/brain/domain/brain_lab.dart';
import 'package:zad/features/brain/domain/brain_week.dart';
import 'package:zad/features/brain/domain/knowledge_map.dart';
import 'package:zad/features/brain/presentation/brain_hub_screen.dart';
import 'package:zad/features/brain/presentation/brain_lab_screen.dart';
import 'package:zad/features/family/data/family_report_pdf.dart';
import 'package:zad/features/family/presentation/family_report_share.dart';
import 'package:zad/features/onboarding/presentation/intro_screen.dart';
import 'package:zad/features/recipes/application/chef_picks_providers.dart';
import 'package:zad/features/recipes/application/recipes_controller.dart';
import 'package:zad/features/recipes/domain/recipe.dart';
import 'package:zad/features/recipes/presentation/cook_along.dart';
import 'package:zad/features/recipes/presentation/recipes_view.dart' as chef_ui;
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/application/family_life_controller.dart';
import 'package:zad/shared/family/application/member_scores_provider.dart';
import 'package:zad/shared/family/data/family_repository.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/family/domain/member_score.dart';
import 'package:zad/shared/inventory/application/pantry_controller.dart';
import 'package:zad/shared/inventory/domain/inventory_item.dart';
import 'package:zad/shared/pdf/pdf_text.dart' show monthlyReportFontAsset;
import 'package:zad/shared/worlds/application/world_views.dart';
import 'package:zad/shared/worlds/domain/family_roster.dart';

import '../support/fonts.dart';
import '../support/shell_harness.dart';

// Test-only fakes: one admin and one child, so the family screen has people.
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
  FamilyLifeView build() => const FamilyLifeView(isLoading: false);
  @override
  Future<void> refresh() async {}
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

/// The two E26d views the family screen and a profile ask for; the rest of the
/// world RPCs keep getting the roster.
Map<String, dynamic> _fakeWorldRpc(String fn, DateTime now) => switch (fn) {
  'zad_view_family_stock' => <String, dynamic>{
    'ok': true,
    'view': 'family_stock',
    'items': 14,
    'low': 3,
    'out': 1,
    'expiring_7d': 2,
    'low_items': <Map<String, dynamic>>[
      <String, dynamic>{'name': 'رز', 'quantity': 1, 'owner_id': 'user-1'},
      <String, dynamic>{'name': 'زيت', 'quantity': 1, 'owner_id': 'user-1'},
    ],
    'members': <Map<String, dynamic>>[
      <String, dynamic>{
        'user_id': 'user-1',
        'is_me': true,
        'items': 9,
        'low': 2,
      },
      <String, dynamic>{'user_id': 'kid', 'is_me': false, 'items': 5, 'low': 1},
    ],
  },
  'zad_view_remote_member' => <String, dynamic>{
    'ok': true,
    'view': 'remote_member',
    'remote': true,
    'kind': 'adult',
    'sections': <String>['stock', 'medicines'],
    'locked': <String>['spending'],
    'askable': <String>['spending'],
    'pending': <String>[],
    'currency': 'CAD',
    'stock': <String, dynamic>{
      'items': 4,
      'low': 1,
      'low_items': <Map<String, dynamic>>[
        <String, dynamic>{'name': 'لبن', 'quantity': 0},
      ],
    },
    'medicines': <String, dynamic>{'active': 2, 'low': 1, 'missed_7d': 1},
    'spending': null,
  },
  _ => _fakeRoster(now),
};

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

class _BrainMap extends KnowledgeMapController {
  @override
  KnowledgeMapView build() => KnowledgeMapView(
    map: buildKnowledgeMap(
      const MapInputs(
        limit: 5000,
        committed: 1200,
        available: 3300,
        subscriptions: <MapLine>[MapLine('نتفليكس', 200, detail: '200/شهر')],
        lowPantry: <MapStock>[MapStock('لبن', '1 علبة')],
      ),
    ),
    currency: 'EGP',
  );

  @override
  Future<void> refresh() async {}
}

class _BrainLab implements BrainLabRemote {
  @override
  Future<ResilienceResult> resilience({
    double oneTimeCost = 0,
    double monthlyCost = 0,
    double monthlyIncomeChange = 0,
  }) async => ResilienceResult.fromJson(const <String, dynamic>{
    'currency': 'EGP',
    'verdict': 'tight',
    'confidence': 'ok',
    'monthly_surplus_now': 2400,
    'monthly_surplus_after': 1100,
    'months': <Object>[],
    'lowest': <String, dynamic>{'month': '2027-01', 'balance': 1800},
    'payback_months': 11,
    'this_month': <String, dynamic>{'verdict': 'noticeable'},
  });

  @override
  Future<BasketResult> basket() async =>
      BasketResult.fromJson(const <String, dynamic>{
        'currency': 'EGP',
        'lines': <Map<String, dynamic>>[
          <String, dynamic>{
            'item': 'رز',
            'store': 'كارفور',
            'qty': 2,
            'unit_price': 32,
            'cost': 64,
          },
          <String, dynamic>{
            'item': 'زيت',
            'store': 'أولاد رجب',
            'qty': 1,
            'unit_price': 78,
            'cost': 78,
          },
        ],
        'unavailable': <String>['زعفران'],
        'total': 142,
        'fees': 0,
      });
}

class _BrainWeek implements BrainWeekRemote {
  @override
  Future<BrainWeek> fetch({int days = 7}) async => BrainWeek(
    learned: <BrainWeekItem>[
      BrainWeekItem(
        id: 'l1',
        toolName: 'remember',
        source: 'app_chat',
        status: 'applied',
        createdAt: DateTime.utc(2026, 12, 1, 18),
        undoable: true,
        summary: 'حفظت إنك بتحب الشاي بالنعناع',
        targetTable: 'zad_memory',
      ),
      BrainWeekItem(
        id: 'l2',
        toolName: 'update_customer_profile',
        source: 'telegram',
        status: 'applied',
        createdAt: DateTime.utc(2026, 11, 30, 9),
        undoable: false,
        summary: 'حدّثت ملفك',
      ),
    ],
    decisions: <BrainWeekItem>[
      BrainWeekItem(
        id: 'd1',
        toolName: 'log_transaction',
        source: 'telegram',
        status: 'applied',
        createdAt: DateTime.utc(2026, 12, 1, 12),
        undoable: true,
        summary: 'سجّلت مصروف بقالة',
        targetTable: 'zad_transactions',
      ),
    ],
  );
}

// The chef: a pantry with three things in it, and one answer from the chef.
// Asking is a tap, so the fake never calls the server.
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

class _Kitchen extends PantryController {
  new(this.items);

  final List<InventoryItem> items;

  @override
  PantryView build() => PantryView(items: items);

  @override
  Future<void> refresh({bool force = false}) async {}
}

InventoryItem _stock(String name, double qty) =>
    InventoryItem(id: name, userId: 'user-1', itemName: name, quantity: qty);

final List<InventoryItem> _kitchen = <InventoryItem>[
  _stock('بيض', 6),
  _stock('طماطم', 3),
  _stock('عدس', 1),
];

ChefSuggestions _chefAnswer(DateTime at) => ChefSuggestions(
  text: 'عندك بيض وطماطم وعدس — ابدأ بالشكشوكة.',
  fetchedAt: at,
  pantrySignature: pantrySignature(_kitchen),
  recipes: const <Recipe>[
    Recipe(
      name: 'شكشوكة',
      prepMinutes: 15,
      costEstimate: 20,
      used: <String>['بيض', 'طماطم'],
      steps: <String>['قطّع الطماطم', 'شوّحها', 'ضيف البيض', 'قدّم'],
      fromInventory: true,
      chefSecret: 'رشة سكر على الطماطم بتكسر الحموضة',
    ),
    Recipe(
      name: 'شوربة عدس',
      prepMinutes: 40,
      costEstimate: 18,
      used: <String>['عدس'],
      steps: <String>['اغسل العدس', 'اسلقه', 'اخلطه', 'قدّم'],
      fromInventory: true,
    ),
    Recipe(
      name: 'مكرونة بالصلصة',
      missing: <String>['مكرونة', 'جبنة'],
      steps: <String>['اسلق', 'اعمل الصلصة', 'قلّب', 'قدّم'],
    ),
  ],
);

void main() {
  final harness = ShellHarness();

  setUpAll(() async {
    tz_data.initializeTimeZones();
    await initializeDateFormatting('ar');
    await harness.open();
  });

  Widget app(ProviderContainer container, Widget home) =>
      UncontrolledProviderScope(
        container: container,
        child: RepaintBoundary(
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: ZadTheme.light(),
            locale: const Locale('ar'),
            home: Directionality(textDirection: TextDirection.rtl, child: home),
          ),
        ),
      );

  testWidgets('welcome, الرئيسية، فلوسي، بيتي، عيلتي', (tester) async {
    await loadZadFonts();
    // The test binding paints every shadow as a solid black outline.
    debugDisableShadows = false;
    // The voice recorder has no plugin in a test: answer its channel with null.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('com.llfbandit.record/messages'),
          (call) async => null,
        );
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('com.llfbandit.record/messages'),
            null,
          ),
    );
    tester.view.devicePixelRatio = 3;
    tester.view.physicalSize = const Size(1080, 2400);
    addTearDown(tester.view.reset);

    final container = harness.container('user-1');
    addTearDown(container.dispose);

    // Closes a permission sheet if one is open, so the screen behind is seen.
    Future<void> dismissSheet() async {
      for (var i = 0; i < 3; i++) {
        await tester.pump(const Duration(milliseconds: 300));
        final close = <Finder>[
          find.text('مش دلوقتي'),
          find.text('تمام'),
        ].where((f) => f.evaluate().isNotEmpty);
        if (close.isEmpty) return;
        await tester.tap(close.first, warnIfMissed: false);
        await tester.pump(const Duration(milliseconds: 400));
      }
    }

    Future<void> shot(String name) async {
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 150));
      }
      await expectLater(
        find.byType(RepaintBoundary).first,
        matchesGoldenFile('out/$name.png'),
      );
    }

    await tester.pumpWidget(app(container, const IntroScreen()));
    await shot('00_welcome');
    for (var page = 1; page <= 3; page++) {
      final next = find.byType(ZadPrimaryButton);
      if (next.evaluate().isEmpty) break;
      await tester.tap(next.first, warnIfMissed: false);
      await shot('0${page}_welcome_page_$page');
    }

    await tester.pumpWidget(app(container, const ZadShell()));

    ZadFourTabBar bar() =>
        tester.widget<ZadFourTabBar>(find.byType(ZadFourTabBar));
    await dismissSheet();
    await shot('10_home');
    var n = 11;
    for (final (tab, name) in <(ZadNavDestination, String)>[
      (ZadNavDestination.money, 'money'),
      (ZadNavDestination.inventory, 'inventory'),
    ]) {
      bar().onNavigate(tab);
      await dismissSheet();
      await shot('${n++}_$name');
    }

    // «بيتي» on the smallest phone the owner uses (360x640) at text scale
    // 1.3, where the scene, the strip and the chip row once covered the
    // content: the content must start high and every chip must be in reach.
    tester.view.physicalSize = const Size(1080, 1920);
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pump(const Duration(milliseconds: 300));
    await shot('12b_household_small_phone');
    tester.platformDispatcher.clearTextScaleFactorTestValue();
    tester.view.physicalSize = const Size(1080, 2400);
    await tester.pump(const Duration(milliseconds: 300));

    // Family with two people, then the member card of the admin.
    // The roster RPC must sit on the root container (the provider that reads
    // it is resolved there). The family override goes on a child, because the
    // harness's own (empty) family override cannot be overridden twice.
    final root = harness.container(
      'user-1',
      extra: [
        worldRpcProvider.overrideWithValue(
          (fn, params) async => _fakeWorldRpc(fn, harness.now),
        ),
      ],
    );
    addTearDown(root.dispose);
    final family = ProviderContainer(
      parent: root,
      overrides: [
        familyControllerProvider.overrideWith(
          () => _Family(
            const FamilyView(status: InFamily(_fakeFamily), userId: 'user-1'),
          ),
        ),
        familyLifeControllerProvider.overrideWith(_Life.new),
        familyMemberScoresProvider.overrideWith((_) async => _fakeScores),
      ],
    );
    addTearDown(family.dispose);
    await tester.pumpWidget(app(family, const ZadShell()));
    await dismissSheet();
    bar().onNavigate(ZadNavDestination.family);
    await dismissSheet();
    // The whole home on a tall screen (scene, people, lounge, chat card and
    // every tile), then back to the phone's size for the pages under it.
    tester.view.physicalSize = const Size(1080, 4200);
    await tester.pump(const Duration(milliseconds: 300));
    await shot('13_family');
    tester.view.physicalSize = const Size(1080, 2400);
    await tester.pump(const Duration(milliseconds: 300));

    Future<void> back() async {
      Navigator.of(tester.element(find.byType(Scaffold).last)).pop();
      await tester.pump(const Duration(milliseconds: 600));
    }

    // The chat is a page of its own.
    await tester.tap(find.byKey(const ValueKey<String>('family-chat-card')));
    await tester.pump(const Duration(milliseconds: 600));
    await shot('13c_family_chat');
    await back();

    // A person's profile, from the stories row: tasks, trees, about.
    await tester.tap(find.text('بابا').first);
    await tester.pump(const Duration(milliseconds: 600));
    await shot('14_member_profile');
    await tester.tap(find.byKey(const ValueKey<String>('profile-tab-1')));
    await shot('14b_member_profile_trees');
    await tester.tap(find.byKey(const ValueKey<String>('profile-tab-2')));
    await shot('14c_member_profile_about');
    await back();

    // The away member's card (E26d) on another person's profile: the tag,
    // stock, medicines, the locked spending and the ask button.
    await tester.tap(find.text('سارة').first);
    await tester.pump(const Duration(milliseconds: 600));
    final remoteCard = find.byKey(const ValueKey<String>('remote-member'));
    if (remoteCard.evaluate().isNotEmpty) {
      await tester.ensureVisible(remoteCard);
    }
    await shot('14d_member_remote_card');
    await back();

    // The add-member sheet, from the plus circle.
    await tester.tap(find.text('إضافة').first);
    await tester.pump(const Duration(milliseconds: 600));
    await shot('15_family_add_sheet');
    await tester.tapAt(const Offset(180, 30));
    await tester.pump(const Duration(milliseconds: 600));

    // The administrator's family report, as the PDF the share sheet gets
    // (there is no rasteriser here, so the file itself goes in the artifact).
    await tester.runAsync(() async {
      final bytes = await buildFamilyReportPdf(
        familyReportRows(_fakeFamily, _fakeScores, thisYear: 2026),
        font: ByteData.sublistView(
          File(monthlyReportFontAsset).readAsBytesSync(),
        ),
        issuedOn: harness.now,
      );
      File('test/visual/out/16_family_report.pdf')
        ..createSync(recursive: true)
        ..writeAsBytesSync(bytes);
    });

    // The members page: the roster with its presence.
    await tester.ensureVisible(find.text('الأعضاء'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('الأعضاء'));
    await tester.pump(const Duration(milliseconds: 600));
    await shot('13b_family_members');

    // Unmount and let timers drain so the test ends clean.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
    // The binding checks this is back before the test ends.
    debugDisableShadows = true;
  });

  testWidgets('عقل زاد: اتعلّمت الأسبوع ده وقرارات بتراجع', (tester) async {
    await loadZadFonts();
    debugDisableShadows = false;
    tester.view.devicePixelRatio = 3;
    tester.view.physicalSize = const Size(1080, 4200);
    addTearDown(tester.view.reset);
    final container = harness.container(
      'user-1',
      extra: [
        knowledgeMapControllerProvider.overrideWith(_BrainMap.new),
        brainWeekRemoteProvider.overrideWithValue(_BrainWeek()),
        familyRosterProvider.overrideWith(
          (_) async => FamilyRoster.tryParse(_fakeRoster(harness.now)),
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(app(container, const BrainHubScreen()));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
    await expectLater(
      find.byType(RepaintBoundary).first,
      matchesGoldenFile('out/17_brain.png'),
    );
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
    debugDisableShadows = true;
  });

  testWidgets('معمل زاد: صمود، أرخص سلة، توزيع المهام', (tester) async {
    await loadZadFonts();
    debugDisableShadows = false;
    tester.view.devicePixelRatio = 3;
    tester.view.physicalSize = const Size(1080, 3600);
    addTearDown(tester.view.reset);
    final container = harness.container(
      'user-1',
      extra: [brainLabRemoteProvider.overrideWithValue(_BrainLab())],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(app(container, const BrainLabScreen()));
    await tester.enterText(find.byType(TextField).first, '25000');
    await tester.tap(find.text('احسب'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('احسب من قايمتي'));
    await tester.pump(const Duration(milliseconds: 300));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
    await expectLater(
      find.byType(RepaintBoundary).first,
      matchesGoldenFile('out/18_brain_lab.png'),
    );
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
    debugDisableShadows = true;
  });

  testWidgets('شيف زاد: المطبخ، الخطوات الثلاث، وأفكار من المخزن', (
    tester,
  ) async {
    await loadZadFonts();
    debugDisableShadows = false;
    tester.view.devicePixelRatio = 3;
    tester.view.physicalSize = const Size(1080, 2400);
    addTearDown(tester.view.reset);
    final root = harness.container('user-1');
    addTearDown(root.dispose);
    // The chef's recipes, pantry and picks are fakes. They sit on a child
    // container, because the harness already overrides the pantry.
    final chef = ProviderContainer(
      parent: root,
      overrides: [
        recipesControllerProvider.overrideWith(
          () => _Chef(RecipesView(suggestions: _chefAnswer(harness.now))),
        ),
        pantryControllerProvider.overrideWith(() => _Kitchen(_kitchen)),
        chefPicksProvider.overrideWithValue(const []),
        // No ad SDK in a test: the banner under the answer stays off.
        adsAllowedProvider.overrideWithValue(false),
      ],
    );
    addTearDown(chef.dispose);

    Future<void> shot(String name) async {
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 150));
      }
      await expectLater(
        find.byType(RepaintBoundary).first,
        matchesGoldenFile('out/$name.png'),
      );
    }

    await tester.pumpWidget(
      app(chef, const Scaffold(body: chef_ui.RecipesView())),
    );
    await shot('19_chef');

    // The same page on the smallest phone the owner uses (360x640 at 3x):
    // the journey strip must be on screen above the answer.
    tester.view.physicalSize = const Size(1080, 1920);
    await tester.pump(const Duration(milliseconds: 300));
    await shot('19b_chef_small_phone');

    // Cooking mode: the pot with one ingredient in, a timed step's ring.
    tester.view.physicalSize = const Size(1080, 2400);
    await tester.pumpWidget(
      app(
        chef,
        Scaffold(
          body: SafeArea(
            child: CookAlongView(
              recipeName: 'شكشوكة',
              ingredients: const <String>['بيض', 'طماطم', 'فلفل'],
              steps: const <String>['قطّع الطماطم', 'اطبخ ٥ دقايق', 'قدّم'],
              onFinish: () {},
              onExit: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('بيض'));
    await shot('19c_chef_cooking');

    // Unmount and let timers drain so the test ends clean.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
    debugDisableShadows = true;
  });
}
