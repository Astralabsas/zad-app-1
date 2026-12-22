// Each section page draws its own scene at the top, and holds on a narrow
// phone with large text.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/inventory/presentation/pantry_view.dart';
import 'package:zad/features/inventory/presentation/pantry_world_scene.dart';
import 'package:zad/features/recipes/application/recipes_controller.dart';
import 'package:zad/features/recipes/presentation/chef_world_scene.dart';
import 'package:zad/features/recipes/presentation/recipes_view.dart' as chef;
import 'package:zad/features/savings/presentation/family_savings_screen.dart';
import 'package:zad/features/savings/presentation/savings_jar_scene.dart';
import 'package:zad/features/smart_home/application/smart_home_controller.dart';
import 'package:zad/features/smart_home/data/ha_client.dart';
import 'package:zad/features/smart_home/presentation/smart_home_scene.dart';
import 'package:zad/features/smart_home/presentation/smart_home_view.dart';
import 'package:zad/features/statement/presentation/statement_import_screen.dart';
import 'package:zad/features/statement/presentation/statement_world_scene.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/bank/data/device_send_key.dart';
import 'package:zad/shared/budget/application/budget_controller.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/data/family_repository.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/inventory/application/pantry_controller.dart'
    as pantry;
import 'package:zad/shared/inventory/application/shopping_controller.dart';
import 'package:zad/shared/inventory/data/pantry_learning.dart';
import 'package:zad/shared/inventory/domain/inventory_item.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';
import 'package:zad/shared/transactions/application/transactions_controller.dart';
import 'package:zad/shared/worlds/world_scene.dart';

import '../support/fonts.dart';
import '../support/quiet_household.dart';

class _Recipes extends RecipesController {
  @override
  RecipesView build() => const RecipesView();
}

class _Budget extends BudgetController {
  @override
  BudgetView build() => const BudgetView();
}

class _Txns extends TransactionsController {
  @override
  TransactionsView build() => const TransactionsView();

  @override
  Future<void> refresh({bool force = false}) async {}
}

class _InFamily extends FamilyController {
  @override
  FamilyView build() => const FamilyView(
    status: InFamily(
      Family(id: 'f1', inviteCode: 'X', members: <FamilyMember>[]),
    ),
    userId: 'u1',
  );

  @override
  Future<void> refresh() async {}
}

class _Kids extends KidsModeController {
  @override
  KidsModeState build() => (manual: false, pinUnlocked: false);
}

class _Vault implements DeviceKeyVault {
  final Map<String, String> data = <String, String>{};
  @override
  Future<String?> read(String key) async => data[key];
  @override
  Future<void> write(String key, String value) async => data[key] = value;
  @override
  Future<void> delete(String key) async => data.remove(key);
}

const List<InventoryItem> _kitchen = <InventoryItem>[
  InventoryItem(id: '1', userId: 'u', itemName: 'بيض', quantity: 6),
  InventoryItem(id: '2', userId: 'u', itemName: 'طماطم', quantity: 3),
];

/// The painted scene [T] on screen.
Finder _scene<T extends CustomPainter>() => find.byWidgetPredicate(
  (w) =>
      w is CustomPaint &&
      w.painter is ScaledScene &&
      (w.painter! as ScaledScene).inner is T,
);

void main() {
  setUpAll(() async {
    tz_data.initializeTimeZones();
    await initializeDateFormatting('ar');
    // Real glyph widths: the test font would fake overflows.
    await loadZadFonts();
  });

  // 320 wide at text scale 1.3: an overflow fails the test by itself.
  Future<void> pump(
    WidgetTester tester,
    Widget home, {
    List<Object> overrides = const <Object>[],
    ProviderContainer? container,
  }) async {
    tester.view
      ..physicalSize = const Size(320, 700)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final app = MaterialApp(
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
    await tester.pumpWidget(
      container != null
          ? UncontrolledProviderScope(container: container, child: app)
          : ProviderScope(overrides: overrides.cast(), child: app),
    );
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  List<Object> house() => <Object>[
    ...quietOrbOverrides,
    adsAllowedProvider.overrideWithValue(false),
    pantry.pantryControllerProvider.overrideWith(
      () => QuietPantry(const pantry.PantryView(items: _kitchen)),
    ),
    shoppingControllerProvider.overrideWith(QuietShopping.new),
  ];

  testWidgets('pantry: the cupboard', (tester) async {
    await pump(
      tester,
      const Scaffold(body: PantryView()),
      overrides: <Object>[
        ...house(),
        pantryLearningViewProvider.overrideWithValue(
          PantryLearningView(const <PantryLearningRow>[]),
        ),
        nowProvider.overrideWithValue(() => DateTime.utc(2026, 9, 25, 9)),
        accountTimeZoneProvider.overrideWithValue('Africa/Cairo'),
      ],
    );
    expect(_scene<PantryWorldScene>(), findsOneWidget);
  });

  testWidgets('chef: the kitchen, above the suggestion card', (tester) async {
    await pump(
      tester,
      const Scaffold(body: chef.RecipesView()),
      overrides: <Object>[
        ...house(),
        recipesControllerProvider.overrideWith(_Recipes.new),
        budgetControllerProvider.overrideWith(_Budget.new),
      ],
    );
    expect(_scene<ChefWorldScene>(), findsOneWidget);
    expect(
      tester.getBottomLeft(_scene<ChefWorldScene>()).dy,
      lessThan(tester.getTopLeft(find.text('شيف زاد جاهزة')).dy),
    );
  });

  testWidgets('savings: the jar, filled from the funds read', (tester) async {
    final dir = await tester.runAsync(
      () => Directory.systemTemp.createTemp('zad_scenes'),
    );
    addTearDown(() => dir!.deleteSync(recursive: true));
    Hive.init(dir!.path);
    final box = await tester.runAsync(
      () => Hive.openBox<String>('b', bytes: Uint8List(0)),
    );
    addTearDown(Hive.close);
    final client = SupabaseClient(
      'http://127.0.0.1:9',
      'test-anon-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient(
        (req) async => http.Response(
          jsonEncode(
            req.url.path.endsWith('/sinking_funds')
                ? <Object>[
                    <String, Object>{
                      'id': 's1',
                      'name': 'العيد',
                      'current_amount': 600,
                      'target_amount': 1000,
                    },
                  ]
                : <Object>[],
          ),
          200,
          request: req,
          headers: <String, String>{'content-type': 'application/json'},
        ),
      ),
    );
    await pump(
      tester,
      const FamilySavingsScreen(),
      overrides: <Object>[
        ...quietOrbOverrides,
        supabaseClientProvider.overrideWithValue(client),
        familyControllerProvider.overrideWith(_InFamily.new),
        localStoreProvider.overrideWithValue(
          ZadLocalStore(
            outbox: box!,
            transactions: box,
            documents: box,
            chat: box,
            inventory: box,
            shopping: box,
            pharmacy: box,
            subscriptions: box,
            device: box,
          ),
        ),
      ],
    );
    expect(_scene<SavingsJarScene>(), findsOneWidget);
    final jar =
        (tester.widget<CustomPaint>(_scene<SavingsJarScene>()).painter!
                    as ScaledScene)
                .inner
            as SavingsJarScene;
    expect(jar.saved.value, 0.6);
  });

  test('the jar share never passes full and is null without a target', () {
    expect(savedShare(const <Map<String, dynamic>>[]), isNull);
    expect(
      savedShare(const <Map<String, dynamic>>[
        <String, dynamic>{'current_amount': 900, 'target_amount': 100},
        <String, dynamic>{'current_amount': 0, 'target_amount': 100},
      ]),
      0.5,
    );
  });

  testWidgets('statement: a blank sheet when there is nothing to plot', (
    tester,
  ) async {
    await pump(
      tester,
      const StatementImportScreen(),
      overrides: <Object>[
        ...quietOrbOverrides,
        adsAllowedProvider.overrideWithValue(false),
        nowProvider.overrideWithValue(() => DateTime.utc(2026, 10, 20, 12)),
        accountTimeZoneProvider.overrideWithValue('Africa/Cairo'),
        transactionsControllerProvider.overrideWith(_Txns.new),
      ],
    );
    expect(_scene<StatementWorldScene>(), findsOneWidget);
    // Paper and lines, and no curve.
    final canvas = tester.renderObject(_scene<StatementWorldScene>());
    expect(
      canvas,
      paints
        ..rrect()
        ..rrect()
        ..line(),
    );
    expect(canvas, isNot(paints..path()));
  });

  for (final connected in <bool>[false, true]) {
    testWidgets('devices: the evening house, connected: $connected', (
      tester,
    ) async {
      final vault = _Vault();
      if (connected) {
        await HaCredentialStore(vault)
            .save(Uri.parse('http://192.168.1.5:8123'), 'tok');
      }
      final c = ProviderContainer(
        overrides: [
          haHttpClientProvider.overrideWithValue(
            MockClient(
              (req) async => http.Response(
                req.url.path == '/api/'
                    ? '{}'
                    : jsonEncode(<Object>[
                        <String, Object>{
                          'entity_id': 'light.a',
                          'state': 'on',
                          'attributes': <String, Object>{},
                        },
                      ]),
                200,
              ),
            ),
          ),
          haCredentialStoreProvider.overrideWithValue(HaCredentialStore(vault)),
          familyControllerProvider.overrideWith(_InFamily.new),
          kidsModeProvider.overrideWith(_Kids.new),
        ],
      );
      addTearDown(c.dispose);
      await pump(tester, const Scaffold(body: SmartHomeView()), container: c);
      expect(_scene<SmartHomeScene>(), findsOneWidget);
      expect(find.byType(Switch), connected ? findsOneWidget : findsNothing);
    });
  }
}
