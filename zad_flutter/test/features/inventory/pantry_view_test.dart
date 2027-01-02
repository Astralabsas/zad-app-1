// The pantry screen: Kotlin's category rules, tabs, search, the expiring
// section and the edit sheet.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/features/inventory/presentation/pantry_merge.dart';
import 'package:zad/features/inventory/presentation/pantry_view.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/ads/presentation/native_ad.dart';
import 'package:zad/shared/inventory/application/pantry_controller.dart'
    as pantry;
import 'package:zad/shared/inventory/application/shopping_controller.dart';
import 'package:zad/shared/inventory/data/household_members.dart';
import 'package:zad/shared/inventory/data/pantry_learning.dart';
import 'package:zad/shared/inventory/data/product_names_repository.dart';
import 'package:zad/shared/inventory/domain/inventory_item.dart';
import 'package:zad/shared/inventory/domain/inventory_rules.dart';
import 'package:zad/shared/inventory/domain/pantry_categories.dart';
import 'package:zad/shared/inventory/domain/product_names.dart';
import 'package:zad/shared/inventory/domain/shortage.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';
import 'package:zad/shared/navigation/destinations.dart';
import 'package:zad/shared/worlds/world_card.dart';
import 'package:zad/shared/worlds/world_scaffold.dart';

import '../../support/quiet_household.dart';

final DateTime _now = DateTime.utc(2026, 9, 25, 9);

InventoryItem _i(
  String id,
  String name, {
  int qty = 5,
  String? category,
  DateTime? expiry,
}) => InventoryItem(
  id: id,
  userId: 'u',
  itemName: name,
  quantity: qty.toDouble(),
  category: category,
  expiryDate: expiry,
);

/// Every pantry card; a tap on one opens «تعديل الصنف» (the pencil became
/// the card itself, ZAD_PLAN ١٠.١ slice 5).
final Finder _cards = find.byWidgetPredicate(
  (w) =>
      w.key is ValueKey<String> &&
      (w.key! as ValueKey<String>).value.startsWith('pantry-card-'),
);

void main() {
  // The world's scene sits above the list, so a screenful holds fewer rows;
  // a tall surface keeps every row built (a real phone scrolls to them).
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    final view =
        TestWidgetsFlutterBinding.instance.platformDispatcher.implicitView!
          ..physicalSize = const Size(800, 2800)
          ..devicePixelRatio = 1;
    addTearDown(view.reset);
    // The scene loops for ever, which pumpAndSettle would wait on; a phone
    // asked for reduced motion holds it still.
    TestWidgetsFlutterBinding
        .instance
        .platformDispatcher
        .accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
      disableAnimations: true,
    );
    addTearDown(
      TestWidgetsFlutterBinding
          .instance
          .platformDispatcher
          .clearAccessibilityFeaturesTestValue,
    );
  });

  setUpAll(() async {
    tz_data.initializeTimeZones();
    await initializeDateFormatting('ar');
  });

  group('categories', () {
    test('a stored category is read through the word rules', () {
      expect(pantryCategoryOf('خضروات', 'x'), 'الخضار');
      expect(pantryCategoryOf('الألبان', 'x'), 'الألبان');
    });

    test('with no useful category, the name decides', () {
      expect(pantryCategoryOf(null, 'كرتونة مياه'), 'المشروبات');
      expect(pantryCategoryOf('عام', 'صابون'), 'العناية');
      expect(pantryCategoryOf(null, 'حاجة'), 'أخرى');
    });

    test("a known name has its own picture, else its category's", () {
      expect(pantryEmojiOf('بيض بلدي', null), '🥚');
      expect(pantryEmojiOf('خيار', null), '🥦');
    });
  });

  testWidgets('brands of water are one card with the house total; a tap '
      'opens them', (tester) async {
    final items = <InventoryItem>[
      _i('w1', 'ماء إيلان', qty: 1, category: 'المشروبات'),
      _i('w2', 'ماء صافي', qty: 3, category: 'المشروبات'),
      _i('w3', 'مياه نستله', qty: 2, category: 'المشروبات'),
    ];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...quietOrbOverrides,
          adsAllowedProvider.overrideWithValue(false),
          nowProvider.overrideWithValue(() => _now),
          accountTimeZoneProvider.overrideWithValue('Africa/Cairo'),
          pantry.pantryControllerProvider.overrideWith(
            () => QuietPantry(pantry.PantryView(items: items)),
          ),
          shoppingControllerProvider.overrideWith(QuietShopping.new),
        ],
        child: MaterialApp(
          theme: ZadTheme.light(),
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(body: PantryView()),
          ),
        ),
      ),
    );
    await tester.pump();
    // The household's chip rail is the way between sections; no second strip.
    expect(
      tester.widget<ZadWorldScaffold>(find.byType(ZadWorldScaffold)).sisters,
      isFalse,
    );
    expect(find.text('مياه'), findsOneWidget);
    expect(find.text('6'), findsOneWidget, reason: 'the house total');
    expect(find.text('ماء صافي'), findsNothing, reason: 'closed by default');
    await tester.tap(find.text('مياه'));
    await tester.pump();
    expect(find.text('ماء صافي'), findsOneWidget);
  });

  group('the screen', () {
    final milk = _i('1', 'لبن', qty: 1, category: 'الألبان');
    final rice = _i('2', 'أرز', category: 'البقالة');
    final yogurt = _i(
      '3',
      'زبادي',
      category: 'الألبان',
      expiry: DateTime.utc(2026, 9, 27),
    );

    Future<void> pump(
      WidgetTester tester, {
      QuietShopping? shopping,
      List<HouseholdSection>? opened,
      bool ads = false,
      ProductMerge? merge,
      ProductNotSame? notSame,
      List<PantryLearningRow> learning = const <PantryLearningRow>[],
    }) => tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...quietOrbOverrides,
          pantryLearningViewProvider.overrideWithValue(
            PantryLearningView(learning),
          ),
          adsAllowedProvider.overrideWithValue(ads),
          if (merge != null) productMergeProvider.overrideWithValue(merge),
          if (notSame != null)
            productNotSameProvider.overrideWithValue(notSame),
          nowProvider.overrideWithValue(() => _now),
          accountTimeZoneProvider.overrideWithValue('Africa/Cairo'),
          pantry.pantryControllerProvider.overrideWith(
            () => QuietPantry(
              pantry.PantryView(
                items: <InventoryItem>[milk, rice, yogurt],
                shortages: <Shortage>[
                  Shortage(item: milk, reason: ShortageReason.runningLow),
                ],
              ),
            ),
          ),
          shoppingControllerProvider.overrideWith(
            () => shopping ?? QuietShopping(),
          ),
        ],
        child: MaterialApp(
          theme: ZadTheme.light(),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: NotificationListener<OpenHouseholdSection>(
              onNotification: (n) {
                opened?.add(n.section);
                return true;
              },
              child: const Scaffold(body: PantryView()),
            ),
          ),
        ),
      ),
    );

    testWidgets('one native ad, well below the − and + of the last row', (
      tester,
    ) async {
      await pump(tester, ads: true);
      await tester.pump();
      expect(find.byType(ZadNativeAd), findsOneWidget);
      final top = tester.getTopLeft(find.byType(ZadNativeAd)).dy;
      for (final icon in <IconData>[Icons.add, Icons.remove]) {
        // The floating add button is not a row control.
        for (final e
            in find
                .descendant(
                  of: find.byType(ZadWorldCard),
                  matching: find.byIcon(icon),
                )
                .evaluate()) {
          final box = e.renderObject! as RenderBox;
          final bottom = box.localToGlobal(Offset(0, box.size.height)).dy;
          expect(top - bottom, greaterThanOrEqualTo(32));
        }
      }
    });

    testWidgets('what runs out first is first, and the row says when', (
      tester,
    ) async {
      PantryLearningRow row(InventoryItem i, double days) => PantryLearningRow(
        itemId: i.id,
        itemName: i.itemName,
        daysLeft: days,
        stagnant: false,
        ask: false,
      );
      await pump(tester, learning: [row(milk, 30), row(rice, 0)]);
      expect(
        tester.getTopLeft(find.text('أرز')).dy,
        lessThan(tester.getTopLeft(find.text('لبن')).dy),
      );
      expect(find.textContaining('المفروض خلص'), findsOneWidget);
      expect(find.textContaining('يخلص خلال'), findsNothing);

      await pump(tester, learning: [row(rice, 2.4)]);
      expect(find.textContaining('يخلص خلال 3 يوم'), findsOneWidget);
    });

    testWidgets('a category chip keeps only its rows', (tester) async {
      await pump(tester);
      expect(find.text('أرز'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilterChip, 'الألبان'));
      await tester.pump();
      expect(find.text('أرز'), findsNothing);
      expect(find.text('لبن'), findsOneWidget);
    });

    testWidgets('search narrows the list, and says so when empty', (
      tester,
    ) async {
      await pump(tester);
      await tester.enterText(find.byType(TextField), 'أرز');
      await tester.pump();
      expect(find.text('لبن'), findsNothing);

      await tester.enterText(find.byType(TextField), 'قهوة');
      await tester.pump();
      expect(find.text('مفيش نتايج'), findsOneWidget);
    });

    testWidgets('«ينتهي قريباً», and no second shortage list here: what to '
        'buy is on the shopping list', (tester) async {
      await pump(tester);
      expect(
        find.textContaining('نواقص المخزون', findRichText: true),
        findsNothing,
      );
      expect(find.text('نزّلها في التسوق'), findsNothing);
      expect(find.text('ينتهي قريباً'), findsOneWidget);
      expect(find.textContaining('باقي 2 يوم'), findsOneWidget);
      expect(find.text('اقتراح وصفة'), findsOneWidget);
    });

    testWidgets('«ادمجهم» merges two names and keeps the chosen one', (
      tester,
    ) async {
      final merges = <String>[];
      await pump(
        tester,
        merge: (keep, other) async => merges.add('$keep<$other'),
      );
      await tester.tap(find.byKey(const ValueKey<String>('pantry-card-1')));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.byKey(const ValueKey<String>('pantry-edit-merge')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('pantry-merge-with-أرز')),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('مفيش رجوع'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey<String>('pantry-merge-keep-أرز')),
      );
      await tester.pumpAndSettle();
      expect(merges, <String>['أرز<لبن']);
      expect(find.text('اتدمجوا في «أرز»'), findsOneWidget);
    });

    testWidgets('«حاجتين مختلفين» records the pair and merges nothing', (
      tester,
    ) async {
      final merges = <String>[];
      final different = <String>[];
      await pump(
        tester,
        merge: (keep, other) async => merges.add('$keep<$other'),
        notSame: (a, b) async => different.add('$a|$b'),
      );
      await tester.tap(find.byKey(const ValueKey<String>('pantry-card-1')));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.byKey(const ValueKey<String>('pantry-edit-merge')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('pantry-merge-with-أرز')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('pantry-merge-not-same')),
      );
      await tester.pumpAndSettle();
      expect(different, <String>['لبن|أرز']);
      expect(merges, isEmpty);
      expect(find.text('تمام، مش هنسألك عنهم تاني'), findsOneWidget);
    });

    test('a name answered «different» is not a merge candidate', () {
      final answers = ProductNames.fromRows(<Map<String, dynamic>>[
        <String, dynamic>{
          'a_key': productKey('أرز'),
          'b_key': productKey('لبن'),
          'verdict': 'different',
          'canonical_name': null,
          'created_at': '2026-10-11T08:00:00Z',
        },
      ]);
      expect(
        mergeCandidates(milk, <InventoryItem>[milk, rice, yogurt], answers),
        <String>['زبادي'],
        reason: 'the rice pair is answered; the yogurt one is still offered',
      );
    });

    testWidgets('a tap on the card opens «تعديل الصنف» on that row', (
      tester,
    ) async {
      await pump(tester);
      await tester.tap(_cards.first);
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('تعديل الصنف'), findsWidgets);
      expect(find.widgetWithText(FilledButton, 'حفظ'), findsOneWidget);
    });
  });

  group('an occasional item (ZAD_PLAN ٣.١٠)', () {
    Future<_EditingPantry> pump(
      WidgetTester tester, {
      double qty = 1,
      String? milkMode,
    }) async {
      final milk = InventoryItem(
        restockMode: milkMode,
        id: '1',
        userId: 'u',
        itemName: 'لبن',
        quantity: qty,
        category: 'الألبان',
        lowStockThreshold: 2,
      );
      final herring = InventoryItem(
        id: '2',
        userId: 'u',
        itemName: 'رنجة',
        quantity: qty,
        category: 'اللحوم',
        occasionalByHistory: true,
      );

      final pantryCtl = _EditingPantry(
        pantry.PantryView(
          items: <InventoryItem>[milk, herring],
          // The controller's own rule: an occasional item at zero is not short.
          shortages: shortagesIn(<InventoryItem>[
            milk,
            herring,
          ], today: DateTime.utc(_now.year, _now.month, _now.day)),
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ...quietOrbOverrides,
            adsAllowedProvider.overrideWithValue(false),
            nowProvider.overrideWithValue(() => _now),
            accountTimeZoneProvider.overrideWithValue('Africa/Cairo'),
            pantry.pantryControllerProvider.overrideWith(() => pantryCtl),
            shoppingControllerProvider.overrideWith(QuietShopping.new),
          ],
          child: MaterialApp(
            theme: ZadTheme.light(),
            home: const Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(body: PantryView()),
            ),
          ),
        ),
      );
      await tester.pump();
      return pantryCtl;
    }

    testWidgets('at zero both leave the page, and it says where they are', (
      tester,
    ) async {
      await pump(tester, qty: 0);
      expect(_cards, findsNothing);
      expect(find.text('كل اللي خلص على قايمة التسوق'), findsOneWidget);
    });

    testWidgets('only the staple wears «منخفض»', (tester) async {
      await pump(tester);
      expect(
        find.textContaining('منخفض', findRichText: true),
        findsOneWidget,
        reason: 'on the milk only',
      );
    });

    Set<String> selected(WidgetTester tester) => tester
        .widget<SegmentedButton<String>>(find.byType(SegmentedButton<String>))
        .selected;

    Future<void> open(WidgetTester tester, Finder card) async {
      await tester.tap(card);
      await tester.pump(const Duration(milliseconds: 500));
    }

    Future<void> choose(WidgetTester tester, String word) async {
      final segment = find.descendant(
        of: find.byType(SegmentedButton<String>),
        matching: find.text(word),
      );
      await tester.ensureVisible(segment);
      await tester.pump();
      await tester.tap(segment);
      await tester.pump();
    }

    Future<void> save(WidgetTester tester) async {
      await tester.tap(find.widgetWithText(FilledButton, 'حفظ'));
      await tester.pump(const Duration(milliseconds: 500));
    }

    testWidgets('a row says its necessity level', (tester) async {
      await pump(tester);
      expect(
        find.textContaining('مهم · ', findRichText: true),
        findsOneWidget,
        reason: 'the milk',
      );
      expect(
        find.textContaining('كمالي · ', findRichText: true),
        findsOneWidget,
        reason: 'the herring',
      );
    });

    testWidgets('the edit dialog says so, and only a change is written', (
      tester,
    ) async {
      final pantryCtl = await pump(tester);

      // The milk: nobody said, so Zad decides; the customer says luxury.
      await open(tester, _cards.first);
      expect(selected(tester), <String>{''});
      await choose(tester, 'كمالي');
      await save(tester);
      expect(pantryCtl.modes, <String?>[restockOccasional]);

      // The herring: occasional by its history only, which is not the
      // customer's word. Saving untouched writes nothing.
      await open(tester, _cards.last);
      expect(selected(tester), <String>{''});
      await save(tester);
      await open(tester, _cards.last);
      await choose(tester, 'ضروري');
      await save(tester);
      expect(pantryCtl.modes, <String?>[
        restockOccasional,
        null,
        restockStaple,
      ]);
      expect(pantryCtl.clears, <bool>[false, false, false]);
    });

    testWidgets('«تلقائي» clears the word a row had; untouched keeps it', (
      tester,
    ) async {
      final pantryCtl = await pump(tester, milkMode: restockStaple);

      await open(tester, _cards.first);
      expect(selected(tester), <String>{restockStaple});
      await save(tester);
      await open(tester, _cards.first);
      await choose(tester, 'تلقائي');
      await save(tester);
      expect(pantryCtl.modes, <String?>[null, null]);
      expect(pantryCtl.clears, <bool>[false, true]);
    });

    testWidgets('the dialog fits a narrow phone', (tester) async {
      tester.view
        ..physicalSize = const Size(320, 700)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pump(tester);
      await tester.ensureVisible(_cards.first);
      await tester.pump();
      await open(tester, _cards.first);
      expect(find.byType(SegmentedButton<String>), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('an edit saves half a kilo as half (ZAD_PLAN ٣.٨)', (
    tester,
  ) async {
    const rice = InventoryItem(
      id: 'r',
      userId: 'u',
      itemName: 'رز',
      quantity: 0.5,
      category: 'البقالة',
    );
    final pantryCtl = _EditingPantry(
      const pantry.PantryView(items: <InventoryItem>[rice]),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...quietOrbOverrides,
          adsAllowedProvider.overrideWithValue(false),
          nowProvider.overrideWithValue(() => _now),
          accountTimeZoneProvider.overrideWithValue('Africa/Cairo'),
          pantry.pantryControllerProvider.overrideWith(() => pantryCtl),
          shoppingControllerProvider.overrideWith(QuietShopping.new),
        ],
        child: MaterialApp(
          theme: ZadTheme.light(),
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(body: PantryView()),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(_cards.first);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.widgetWithText(FilledButton, 'حفظ'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(pantryCtl.quantities, <double>[0.5]);
  });

  group('the expiry field (2026-11-12: 0 of 40 rows had a date)', () {
    // 21:30 UTC is already the 13th in Riyadh, still the 12th on a UTC
    // device: the chips must count from the account's day.
    final late = DateTime.utc(2026, 11, 12, 21, 30);

    Future<_AddingPantry> openAdd(
      WidgetTester tester, {
      String? refuse,
      List<HouseholdMember> members = const <HouseholdMember>[],
    }) async {
      final pantryCtl = _AddingPantry(refuse);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ...quietOrbOverrides,
            adsAllowedProvider.overrideWithValue(false),
            nowProvider.overrideWithValue(() => late),
            householdMembersProvider.overrideWith((ref) async => members),
            accountTimeZoneProvider.overrideWithValue('Asia/Riyadh'),
            pantry.pantryControllerProvider.overrideWith(() => pantryCtl),
            shoppingControllerProvider.overrideWith(QuietShopping.new),
          ],
          child: MaterialApp(
            theme: ZadTheme.light(),
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                body: Builder(
                  builder: (context) => TextButton(
                    onPressed: () => showAddPantrySheet(context),
                    child: const Text('open'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      return pantryCtl;
    }

    Future<void> tapVisible(WidgetTester tester, Finder f) async {
      await tester.ensureVisible(f);
      await tester.pumpAndSettle();
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    testWidgets('on a 360x640 phone, with the keyboard up, the save and '
        'cancel buttons stay inside the dialog', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await openAdd(tester);

      final dialog = find.byType(Dialog);
      void expectButtonsInside() {
        final box = tester.getRect(dialog);
        for (final button in <Finder>[
          find.widgetWithText(FilledButton, 'حفظ'),
          find.byType(OutlinedButton),
        ]) {
          final rect = tester.getRect(button);
          expect(rect.top, greaterThanOrEqualTo(box.top));
          expect(rect.bottom, lessThanOrEqualTo(box.bottom));
        }
      }

      expectButtonsInside();
      tester.view.viewInsets = const FakeViewPadding(bottom: 280);
      await tester.pumpAndSettle();
      expectButtonsInside();
      tester.view.resetViewInsets();
    });

    testWidgets('the title and close X stay in view when the body scrolls', (
      tester,
    ) async {
      tester.view
        ..physicalSize = const Size(360, 800)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await openAdd(tester);

      final title = find.text('إضافة منتج جديد');
      final body = find.descendant(
        of: find.byType(Dialog),
        matching: find.byType(SingleChildScrollView),
      );
      await tester.drag(body, const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(title, findsOneWidget);
      expect(
        tester.getRect(title).top,
        greaterThanOrEqualTo(tester.getRect(find.byType(Dialog)).top),
      );
      expect(find.byIcon(Icons.close), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('«أسبوع» stores today + 7 in the account zone', (tester) async {
      final pantryCtl = await openAdd(tester);
      expect(find.text('2025-12-31'), findsNothing, reason: 'the stale hint');
      await tester.enterText(find.byType(TextField).first, 'صابون');
      await tapVisible(tester, find.widgetWithText(ChoiceChip, 'أسبوع'));
      await tapVisible(tester, find.widgetWithText(FilledButton, 'حفظ'));
      expect(pantryCtl.added.single.expiry, DateTime.utc(2026, 11, 20));
    });

    testWidgets('«لمين؟» shows only for a home of two or more, and is sent', (
      tester,
    ) async {
      final alone = await openAdd(
        tester,
        members: const [HouseholdMember(id: 'me', name: 'أنا', isSelf: true)],
      );
      expect(find.text('لمين؟'), findsNothing);
      expect(alone.added, isEmpty);
      await tester.pumpWidget(const SizedBox());

      final pantryCtl = await openAdd(
        tester,
        members: const [
          HouseholdMember(id: 'me', name: 'أنا', isSelf: true),
          HouseholdMember(id: 'sara', name: 'سارة', isSelf: false),
        ],
      );
      expect(find.text('لمين؟'), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, 'صابون');
      await tapVisible(
        tester,
        find.widgetWithText(DropdownMenu<String>, 'أنا'),
      );
      await tester.tap(find.text('سارة').last);
      await tester.pumpAndSettle();
      await tapVisible(tester, find.widgetWithText(FilledButton, 'حفظ'));
      expect(pantryCtl.memberIds.single, 'sara');
    });

    testWidgets('a write the door would refuse says why and keeps the sheet', (
      tester,
    ) async {
      final pantryCtl = await openAdd(tester, refuse: 'name_invalid');
      await tester.enterText(find.byType(TextField).first, 'صابون');
      await tapVisible(tester, find.widgetWithText(FilledButton, 'حفظ'));

      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.textContaining('٢ لـ١٢٠'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'حفظ'), findsOneWidget);
      expect(pantryCtl.added, isEmpty);
    });

    testWidgets('left empty, the guess is shown as an estimate and saved', (
      tester,
    ) async {
      final pantryCtl = await openAdd(tester);
      await tester.enterText(find.byType(TextField).first, 'لبن');
      await tester.pump();
      expect(find.textContaining('تقديري:'), findsOneWidget);
      await tapVisible(tester, find.widgetWithText(FilledButton, 'حفظ'));
      expect(
        pantryCtl.added.single.expiry,
        DateTime.utc(2026, 11, 20),
        reason: 'dairy keeps about a week',
      );
    });

    testWidgets('× clears a pick; cleaning things get no guess', (
      tester,
    ) async {
      final pantryCtl = await openAdd(tester);
      await tester.enterText(find.byType(TextField).first, 'صابون');
      await tester.pump();
      expect(find.textContaining('تقديري:'), findsNothing);
      await tapVisible(tester, find.widgetWithText(ChoiceChip, 'شهر'));
      expect(find.byTooltip('امسح التاريخ'), findsOneWidget);
      await tapVisible(tester, find.byTooltip('امسح التاريخ'));
      expect(find.byTooltip('امسح التاريخ'), findsNothing);
      await tapVisible(tester, find.widgetWithText(FilledButton, 'حفظ'));
      expect(pantryCtl.added.single.expiry, isNull);
    });

    testWidgets('the edit dialog writes a new date, a clear, or nothing', (
      tester,
    ) async {
      final yogurt = _i(
        'y',
        'زبادي',
        category: 'الألبان',
        expiry: DateTime.utc(2026, 11, 15),
      );
      final rice = _i('r', 'أرز', category: 'البقالة');
      final written = <Object?>[];
      Future<void> edit(InventoryItem item) async {
        final pantryCtl = _EditingPantry(
          pantry.PantryView(items: <InventoryItem>[item]),
          written,
        );
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              ...quietOrbOverrides,
              adsAllowedProvider.overrideWithValue(false),
              nowProvider.overrideWithValue(() => late),
              accountTimeZoneProvider.overrideWithValue('Asia/Riyadh'),
              pantry.pantryControllerProvider.overrideWith(() => pantryCtl),
              shoppingControllerProvider.overrideWith(QuietShopping.new),
            ],
            child: MaterialApp(
              theme: ZadTheme.light(),
              home: const Directionality(
                textDirection: TextDirection.rtl,
                child: Scaffold(body: PantryView()),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.tap(_cards.first);
        await tester.pumpAndSettle();
      }

      // The rice: «شهر» → the account's today + 30.
      await edit(rice);
      await tapVisible(tester, find.widgetWithText(ChoiceChip, 'شهر'));
      await tapVisible(tester, find.widgetWithText(FilledButton, 'حفظ'));
      // The yoghurt: × clears its date.
      await edit(yogurt);
      await tapVisible(tester, find.byTooltip('امسح التاريخ'));
      await tapVisible(tester, find.widgetWithText(FilledButton, 'حفظ'));
      // Untouched: nothing is written.
      await edit(yogurt);
      await tapVisible(tester, find.widgetWithText(FilledButton, 'حفظ'));
      expect(written, <Object?>[DateTime.utc(2026, 12, 13), 'cleared', null]);
    });
  });
}

/// A pantry that records the word each [edit] carried.
class _EditingPantry extends QuietPantry {
  new(super.view, [List<Object?>? expiries])
    : expiries = expiries ?? <Object?>[];

  final List<String?> modes = <String?>[];
  final List<bool> clears = <bool>[];
  final List<double> quantities = <double>[];

  /// The expiry each edit wrote: a date, null (untouched) or 'cleared'.
  final List<Object?> expiries;

  @override
  Future<void> edit(
    InventoryItem item, {
    required String itemName,
    required double quantity,
    String? unit,
    String? restockMode,
    bool clearRestockMode = false,
    DateTime? expiryDate,
    bool clearExpiry = false,
  }) async {
    modes.add(restockMode);
    clears.add(clearRestockMode);
    quantities.add(quantity);
    expiries.add(clearExpiry ? 'cleared' : expiryDate);
  }
}

/// A pantry that records what each [add] carried.
class _AddingPantry extends QuietPantry {
  new([this.refuseWith]);

  /// When set, every add is refused the way the repository refuses what the
  /// door would: before anything is saved.
  final String? refuseWith;

  final List<String?> memberIds = <String?>[];

  final List<({String name, String? category, DateTime? expiry})> added =
      <({String name, String? category, DateTime? expiry})>[];

  @override
  Future<void> add({
    required String itemName,
    double quantity = 1,
    String? unit,
    String? category,
    double? lowStockThreshold,
    DateTime? expiryDate,
    String? memberId,
  }) async {
    memberIds.add(memberId);
    if (refuseWith case final reason?) throw InventoryRuleViolation(reason);
    added.add((name: itemName, category: category, expiry: expiryDate));
  }
}
