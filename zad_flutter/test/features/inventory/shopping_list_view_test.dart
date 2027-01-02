// The shopping list: Kotlin's basket header, priority chips, share text and
// the tap-only smart fill.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/inventory/data/shopping_ai_remote.dart';
import 'package:zad/features/inventory/data/shopping_allergy.dart';
import 'package:zad/features/inventory/presentation/shopping_list_view.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/ads/application/interstitials.dart';
import 'package:zad/shared/ads/presentation/inline_ad.dart';
import 'package:zad/shared/budget/application/budget_controller.dart';
import 'package:zad/shared/inventory/application/pantry_controller.dart';
import 'package:zad/shared/inventory/application/shopping_controller.dart';
import 'package:zad/shared/inventory/domain/inventory_item.dart';
import 'package:zad/shared/inventory/domain/shopping_item.dart';

import '../../support/quiet_household.dart';

ShoppingItem _s(
  String id,
  String name, {
  double price = 0,
  ShoppingPriority priority = ShoppingPriority.medium,
  int qty = 1,
  String? store,
}) => ShoppingItem(
  id: id,
  userId: 'u',
  itemName: name,
  quantity: qty,
  estimatedPrice: price,
  priority: priority,
  store: store,
);

class _List extends QuietShopping {
  new(this.items);

  final List<ShoppingItem> items;
  int refreshes = 0;
  final List<(String, bool)> toggled = <(String, bool)>[];

  @override
  ShoppingView build() => ShoppingView(items: items);

  @override
  Future<void> refresh() async => refreshes++;

  @override
  Future<void> toggle(String id, {required bool purchased}) async =>
      toggled.add((id, purchased));
}

/// A list that really ticks, or refuses to.
class _Ticking extends _List {
  new(super.items, {this.refuse = false});

  final bool refuse;

  @override
  Future<void> toggle(String id, {required bool purchased}) async {
    await super.toggle(id, purchased: purchased);
    if (refuse) throw StateError('the save was refused');
    state = ShoppingView(
      items: <ShoppingItem>[
        for (final i in state.items)
          if (i.id == id) i.copyWith(isPurchased: purchased) else i,
      ],
    );
  }
}

class _Breaks implements Interstitials {
  final List<InterstitialBreak> seen = <InterstitialBreak>[];

  @override
  Future<bool> atBreak(InterstitialBreak kind) async {
    seen.add(kind);
    return false;
  }

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Allergy implements ShoppingAllergyRemote {
  new(this.flags);

  /// Null: the server cannot be reached.
  final Map<String, String>? flags;

  @override
  Future<Map<String, String>> fetch() async =>
      flags ?? (throw StateError('offline'));
}

class _Budget extends BudgetController {
  @override
  BudgetView build() => const BudgetView();
}

class _Ai implements ShoppingAiRemote {
  int calls = 0;
  bool fail = false;

  @override
  Future<List<GrocerySuggestion>> suggest({
    required String userId,
    required String inventory,
    int familySize = 4,
  }) async {
    calls++;
    if (fail) throw StateError('offline');
    return const <GrocerySuggestion>[
      (name: 'بيض', quantity: '30', reason: 'مفيش في المخزن'),
    ];
  }

  @override
  Future<double?> estimatePrice({
    required String userId,
    required String itemName,
    String location = '',
    String currency = '',
  }) async => null;
}

void main() {
  test('the basket is unknown until some line has a price', () {
    expect(basketTotal(<ShoppingItem>[_s('1', 'a')]), isNull);
    expect(
      basketTotal(<ShoppingItem>[
        _s('1', 'a', price: 10, qty: 3),
        _s('2', 'b'),
      ]),
      30,
    );
  });

  test('the share text lists the lines and the total', () {
    final text = shoppingShareText(zadL10nArabic, <ShoppingItem>[
      _s('1', 'لبن', price: 20, qty: 2),
    ], 'ج.م');
    expect(text, contains('قائمة تسوق زاد:'));
    expect(text, contains('• لبن × 2'));
    expect(text, contains('الإجمالي: 40 ج.م'));
  });

  test('a total over some of the lines says it is one', () {
    final text = shoppingShareText(zadL10nArabic, <ShoppingItem>[
      _s('1', 'لبن', price: 20, qty: 2),
      _s('2', 'عيش'),
      _s('3', 'بيض'),
    ], 'ج.م');
    expect(text, contains('الإجمالي: 40 ج.م (تقدير لـ 1 من 3 صنف)'));
  });

  test('the share text follows the app language, not the item names', () {
    // ZAD_PLAN ١٠.١٦: the words around the list are the customer's
    // language; the names are what they typed.
    final text = shoppingShareText(
      lookupZadL10n(const Locale('en')),
      <ShoppingItem>[_s('1', 'لبن', price: 20, qty: 2), _s('2', 'عيش')],
      'EGP',
    );
    expect(text, startsWith('Zad shopping list:'));
    expect(text, contains('• لبن × 2'));
    expect(text, contains('Total: 40 EGP (estimate for 1 of 2 items)'));
    expect(text, isNot(contains('الإجمالي')));
  });

  test('the share text gives a staple one bullet, with its brands', () {
    final text = shoppingShareText(zadL10nArabic, <ShoppingItem>[
      _s('1', 'ماء إيلان'),
      _s('2', 'مياه داساني'),
      _s('3', 'لبن'),
    ], '');
    expect(text, contains('• مياه (إيلان / داساني)'));
    expect(text, contains('• لبن'));
    expect(text, isNot(contains('ماء إيلان')));
  });

  late _List list;
  late _Breaks breaks;

  Future<_Ai> pump(
    WidgetTester tester, {
    bool failAi = false,
    List<ShoppingItem>? items,
    List<InventoryItem> pantry = const <InventoryItem>[],
    bool still = true,
    bool ticking = false,
    bool refuse = false,
    Map<String, String>? allergies = const <String, String>{},
  }) async {
    tester.view
      ..physicalSize = const Size(430, 1600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final ai = _Ai()..fail = failAi;
    final lines =
        items ??
        <ShoppingItem>[
          _s('1', 'لبن', priority: ShoppingPriority.high),
          _s('2', 'مناديل', priority: ShoppingPriority.low),
        ];
    list = ticking ? _Ticking(lines, refuse: refuse) : _List(lines);
    breaks = _Breaks();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...quietOrbOverrides,
          adsAllowedProvider.overrideWithValue(false),
          interstitialsProvider.overrideWithValue(breaks),
          shoppingControllerProvider.overrideWith(() => list),
          pantryControllerProvider.overrideWith(
            () => QuietPantry(PantryView(items: pantry)),
          ),
          budgetControllerProvider.overrideWith(_Budget.new),
          shoppingAiRemoteProvider.overrideWithValue(ai),
          shoppingAllergyRemoteProvider.overrideWithValue(_Allergy(allergies)),
          signedInUserIdProvider.overrideWithValue(() => 'u'),
        ],
        child: MaterialApp(
          theme: ZadTheme.light(),
          locale: const Locale('ar'),
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          // The world's scene loops for ever; a still phone lets the test
          // settle.
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: still),
            child: child!,
          ),
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(body: ShoppingListView()),
          ),
        ),
      ),
    );
    return ai;
  }

  testWidgets('an unpriced basket is a dash with no currency', (tester) async {
    await pump(tester);
    await tester.pump();
    expect(find.text('—'), findsOneWidget);
  });

  testWidgets('opening the list reads the server, not only the cache', (
    tester,
  ) async {
    // A line the bot wrote while a live change was missed (2026-10-31).
    await pump(tester);
    await tester.pump();
    expect(list.refreshes, 1);
  });

  testWidgets('an unbought line says its necessity level', (tester) async {
    // «لبن» has no pantry row; «رنجة» takes its row's. A narrow phone: no
    // overflow.
    await pump(
      tester,
      items: <ShoppingItem>[_s('1', 'لبن'), _s('2', 'رنجة')],
      pantry: <InventoryItem>[
        const InventoryItem(
          id: 'p',
          userId: 'u',
          itemName: 'رنجة',
          quantity: 0,
          restockMode: restockOccasional,
        ),
      ],
    );
    tester.view.physicalSize = const Size(320, 1600);
    await tester.pump();
    expect(find.textContaining('متوسط · مهم'), findsOneWidget);
    expect(find.textContaining('متوسط · كمالي'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a flagged line carries the allergy badge, others do not', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pump(
      tester,
      items: <ShoppingItem>[_s('1', 'طحينة'), _s('2', 'مناديل')],
      allergies: <String, String>{'طحينة': 'سمسم'},
    );
    tester.view.physicalSize = const Size(320, 1600);
    await tester.pumpAndSettle();
    expect(find.text('تنبيه حساسية: سمسم'), findsOneWidget);
    expect(
      find.bySemanticsLabel('تنبيه حساسية: سمسم في طحينة'),
      findsOneWidget,
    );
    expect(find.text('طحينة'), findsOneWidget, reason: 'still on the list');
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('a folded group still shows a flagged brand', (tester) async {
    await pump(
      tester,
      items: <ShoppingItem>[_s('1', 'ماء إيلان'), _s('2', 'مياه داساني')],
      allergies: <String, String>{'مياه داساني': 'سمسم'},
    );
    await tester.pumpAndSettle();
    expect(find.text('تنبيه حساسية: سمسم'), findsOneWidget);
  });

  testWidgets('a failed allergy read leaves the list as it is', (tester) async {
    await pump(tester, allergies: null);
    await tester.pumpAndSettle();
    expect(find.text('لبن'), findsOneWidget);
    expect(find.text('مناديل'), findsOneWidget);
    expect(find.textContaining('تنبيه حساسية'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('priority chips keep only their lines', (tester) async {
    await pump(tester);
    expect(find.text('لبن'), findsOneWidget);
    expect(find.text('مناديل'), findsOneWidget);

    await tester.tap(find.text('حرج').first);
    await tester.pump();
    expect(find.text('مناديل'), findsNothing);
  });

  testWidgets('no model call on open; the smart fill asks, on a tap', (
    tester,
  ) async {
    final ai = await pump(tester);
    await tester.pump();
    expect(ai.calls, 0);

    await tester.tap(find.text('تعبئة ذكية'));
    await tester.pumpAndSettle();
    expect(ai.calls, 1);
    expect(find.text('قد تحتاج أيضاً'), findsOneWidget);
    expect(find.text('بيض · 30'), findsOneWidget);
  });

  testWidgets('the smart fill answer carries one inline ad', (tester) async {
    await pump(tester);
    await tester.pump();
    expect(find.byType(ZadInlineAd), findsNothing);
    await tester.tap(find.text('تعبئة ذكية'));
    await tester.pumpAndSettle();
    expect(find.byType(ZadInlineAd), findsOneWidget);
  });

  testWidgets('a failed smart fill shows no ad', (tester) async {
    await pump(tester, failAi: true);
    await tester.pump();
    await tester.tap(find.text('تعبئة ذكية'));
    await tester.pumpAndSettle();
    expect(find.byType(ZadInlineAd), findsNothing);
  });

  testWidgets('seven lines of water are one line, read against the pantry', (
    tester,
  ) async {
    await pump(
      tester,
      items: <ShoppingItem>[
        _s('1', 'ماء إيلان', qty: 4),
        _s('2', 'مياه داساني جالون', qty: 4),
        _s('3', 'عبوة مياه', qty: 5),
        _s('4', 'كرتونة ماية', qty: 4),
        _s('5', 'بيض', qty: 3),
      ],
      pantry: const <InventoryItem>[
        InventoryItem(
          id: 'p1',
          userId: 'u',
          itemName: 'مياه نستله',
          quantity: 6,
          unit: 'زجاجة',
        ),
      ],
    );
    expect(find.text('مياه · 4 أنواع'), findsOneWidget);
    expect(find.textContaining('في البيت 6 — مش ناقص'), findsOneWidget);
    expect(find.text('ماء إيلان × 4'), findsNothing);
    expect(find.text('بيض × 3'), findsOneWidget);

    // The brands are there, on a tap.
    await tester.tap(find.byTooltip('وريني الأنواع'));
    await tester.pump();
    expect(find.text('ماء إيلان × 4'), findsOneWidget);
    expect(find.text('كرتونة ماية × 4'), findsOneWidget);
  });

  testWidgets('has no overflow at 360x640', (tester) async {
    await pump(tester);
    tester.view
      ..physicalSize = const Size(360, 640)
      ..devicePixelRatio = 1;
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('التسوق'), findsOneWidget);
  });

  testWidgets('with disableAnimations the scene is still', (tester) async {
    await pump(tester);
    await tester.pump(const Duration(seconds: 1));
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('lines are grouped under the shop they are bought at', (
    tester,
  ) async {
    await pump(
      tester,
      items: <ShoppingItem>[
        _s('1', 'حمص', store: 'بنده'),
        _s('2', 'حليب', store: 'بنده'),
        _s('3', 'خل', store: 'الدانوب'),
        _s('4', 'عيش'),
      ],
    );
    expect(find.text('بنده'), findsOneWidget);
    expect(find.text('الدانوب'), findsOneWidget);
    expect(find.text('أي محل'), findsOneWidget);
    expect(find.text('من محلين'), findsOneWidget, reason: 'the state line');
    expect(find.textContaining('4 حاجات'), findsOneWidget, reason: 'eyebrow');
  });

  testWidgets('tapping a line buys it, and its drawing flies to the pantry '
      'counter', (tester) async {
    await pump(tester, still: false);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('لبن'));
    await tester.pump();
    expect(list.toggled, <(String, bool)>[('1', true)]);
    // The flight is on the overlay for 600 ms, then gone.
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey<String>('art-flight')), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const ValueKey<String>('art-flight')), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('with disableAnimations a bought line flies nowhere', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.text('لبن'));
    await tester.pump();
    expect(list.toggled, hasLength(1));
    expect(find.byKey(const ValueKey<String>('art-flight')), findsNothing);
  });

  testWidgets('the tick that finishes the list is one break', (tester) async {
    await pump(tester, ticking: true);
    await tester.tap(find.text('لبن'));
    await tester.pump();
    expect(breaks.seen, isEmpty, reason: 'مناديل is still to buy');

    await tester.tap(find.text('مناديل'));
    await tester.pump();
    expect(breaks.seen, <InterstitialBreak>[InterstitialBreak.shoppingDone]);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('two quick ticks that finish the list are one break', (
    tester,
  ) async {
    await pump(tester, ticking: true);
    await tester.tap(find.text('لبن'));
    await tester.tap(find.text('مناديل'));
    await tester.pump();
    expect(breaks.seen, hasLength(1));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('ticking all of a staple that finishes the list is one break', (
    tester,
  ) async {
    await pump(
      tester,
      ticking: true,
      items: <ShoppingItem>[_s('1', 'ماء إيلان'), _s('2', 'مياه داساني')],
    );
    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    expect(list.toggled, <(String, bool)>[('1', true), ('2', true)]);
    expect(breaks.seen, <InterstitialBreak>[InterstitialBreak.shoppingDone]);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('unticking is no break', (tester) async {
    await pump(
      tester,
      ticking: true,
      items: <ShoppingItem>[_s('1', 'لبن').copyWith(isPurchased: true)],
    );
    await tester.tap(find.text('لبن'));
    await tester.pump();
    expect(list.toggled, <(String, bool)>[('1', false)]);
    expect(breaks.seen, isEmpty);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a refused save is no break', (tester) async {
    await pump(
      tester,
      ticking: true,
      refuse: true,
      items: <ShoppingItem>[_s('1', 'لبن')],
    );
    final errors = <Object>[];
    await runZonedGuarded(() async {
      await tester.tap(find.text('لبن'));
      await tester.pump();
    }, (e, _) => errors.add(e));
    expect(errors.single, isStateError);
    expect(breaks.seen, isEmpty);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the pantry counter reads the real pantry', (tester) async {
    await pump(
      tester,
      pantry: const <InventoryItem>[
        InventoryItem(id: 'p1', userId: 'u', itemName: 'أرز', quantity: 2),
        InventoryItem(id: 'p2', userId: 'u', itemName: 'سكر', quantity: 1),
      ],
    );
    expect(find.text('في المخزن صنفين'), findsOneWidget);
  });

  testWidgets('the add bar docks under the list and adds a typed name', (
    tester,
  ) async {
    await pump(tester);
    await tester.enterText(find.byType(TextField), 'خيار');
    await tester.pump();
    await tester.tap(find.byTooltip('ضيف'));
    await tester.pump();
    expect((list as QuietShopping).added, <String>['خيار']);
    final bar = tester.getRect(find.byType(TextField));
    final scroll = tester.getRect(find.byType(CustomScrollView));
    expect(scroll.bottom, lessThanOrEqualTo(bar.top));
  });
}
