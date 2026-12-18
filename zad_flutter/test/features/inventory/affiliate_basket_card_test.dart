import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/inventory/data/shopping_allergy.dart';
import 'package:zad/features/inventory/presentation/affiliate_basket_card.dart';
import 'package:zad/features/inventory/presentation/shopping_list_view.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/budget/application/budget_controller.dart';
import 'package:zad/shared/chat/application/chat_controller.dart';
import 'package:zad/shared/inventory/application/pantry_controller.dart';
import 'package:zad/shared/inventory/application/shopping_controller.dart';
import 'package:zad/shared/inventory/domain/shopping_item.dart';
import 'package:zad/shared/navigation/shell_navigation.dart';

import '../../support/quiet_household.dart';

class _List extends QuietShopping {
  new(this.items);

  final List<ShoppingItem> items;

  @override
  ShoppingView build() => ShoppingView(items: items);
}

class _Budget extends BudgetController {
  @override
  BudgetView build() => const BudgetView();
}

class _Allergy implements ShoppingAllergyRemote {
  @override
  Future<Map<String, String>> fetch() async => const <String, String>{};
}

class _Chat extends ChatController {
  final List<String> sent = <String>[];

  @override
  ChatView build() => const ChatView();

  @override
  Future<void> send(String raw, {bool viaVoice = false}) async => sent.add(raw);
}

ShoppingItem _item(String id, String name, {bool bought = false}) =>
    ShoppingItem(id: id, userId: 'u', itemName: name, isPurchased: bought);

void main() {
  Future<void> pumpCard(
    WidgetTester tester, {
    required Locale locale,
    required int itemCount,
    required VoidCallback onBuildBasket,
    VoidCallback? onLearnMore,
    Size size = const Size(360, 640),
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: ZadTheme.light(),
        locale: locale,
        supportedLocales: ZadL10n.supportedLocales,
        localizationsDelegates: ZadL10n.localizationsDelegates,
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: AffiliateBasketCard(
              itemCount: itemCount,
              onBuildBasket: onBuildBasket,
              onLearnMore: onLearnMore,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('renders Arabic disclosure and triggers 1-tap callback', (
    tester,
  ) async {
    var taps = 0;
    var learnMoreTaps = 0;
    await pumpCard(
      tester,
      locale: const Locale('ar'),
      itemCount: 4,
      onBuildBasket: () => taps++,
      onLearnMore: () => learnMoreTaps++,
    );
    expect(find.text('روابط أفلييت أمازون وشي إن'), findsOneWidget);
    expect(
      find.text(
        'إفصاح الشراكة: قد يحصل زاد على عمولة دون أي تكلفة إضافية عليك.',
      ),
      findsOneWidget,
    );
    expect(find.text('جهّز السلة الذكية (4)'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(
      find.byKey(const ValueKey<String>('shopping-affiliate-basket-btn')),
    );
    await tester.pump();
    expect(taps, 1);

    await tester.tap(
      find.byKey(const ValueKey<String>('shopping-affiliate-learn-more-btn')),
    );
    await tester.pump();
    expect(learnMoreTaps, 1);
  });

  testWidgets('renders English disclosure with zero overflow at 360x640', (
    tester,
  ) async {
    var taps = 0;
    await pumpCard(
      tester,
      locale: const Locale('en'),
      itemCount: 3,
      onBuildBasket: () => taps++,
      onLearnMore: () {},
    );
    expect(find.text('Amazon & SHEIN affiliate links'), findsOneWidget);
    expect(
      find.text(
        'Affiliate disclosure: Zad may earn a commission at no extra cost '
        'to you.',
      ),
      findsOneWidget,
    );
    expect(find.text('Prepare smart basket (3)'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(
      find.byKey(const ValueKey<String>('shopping-affiliate-basket-btn')),
    );
    await tester.pump();
    expect(taps, 1);
  });

  testWidgets('renders Turkish disclosure with zero overflow at 360x640', (
    tester,
  ) async {
    var taps = 0;
    await pumpCard(
      tester,
      locale: const Locale('tr'),
      itemCount: 2,
      onBuildBasket: () => taps++,
    );
    expect(
      find.text('Amazon ve SHEIN iş ortaklığı bağlantıları'),
      findsOneWidget,
    );
    expect(
      find.text(
        'İş ortaklığı açıklaması: Zad, size ek maliyet olmadan komisyon '
        'kazanabilir.',
      ),
      findsOneWidget,
    );
    expect(find.text('Akıllı sepeti hazırla (2)'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('shopping-affiliate-learn-more-btn')),
      findsNothing,
    );
    expect(tester.takeException(), isNull);

    await tester.tap(
      find.byKey(const ValueKey<String>('shopping-affiliate-basket-btn')),
    );
    await tester.pump();
    expect(taps, 1);
  });

  group('ShoppingListView wiring', () {
    Future<_Chat> pumpShopping(
      WidgetTester tester, {
      required List<ShoppingItem> items,
      Locale locale = const Locale('ar'),
    }) async {
      tester.view
        ..physicalSize = const Size(360, 640)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final chat = _Chat();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ...quietOrbOverrides,
            adsAllowedProvider.overrideWithValue(false),
            shoppingControllerProvider.overrideWith(() => _List(items)),
            pantryControllerProvider.overrideWith(QuietPantry.new),
            budgetControllerProvider.overrideWith(_Budget.new),
            shoppingAllergyRemoteProvider.overrideWithValue(_Allergy()),
            signedInUserIdProvider.overrideWithValue(() => 'u'),
            chatControllerProvider.overrideWith(() => chat),
          ],
          child: MaterialApp(
            theme: ZadTheme.light(),
            locale: locale,
            supportedLocales: ZadL10n.supportedLocales,
            localizationsDelegates: ZadL10n.localizationsDelegates,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: child!,
            ),
            home: const Scaffold(body: ShoppingListView()),
          ),
        ),
      );
      await tester.pump();
      return chat;
    }

    testWidgets('shows card when outstanding items exist and opens chat', (
      tester,
    ) async {
      final chat = await pumpShopping(
        tester,
        items: <ShoppingItem>[_item('1', 'لبن'), _item('2', 'أرز')],
        locale: const Locale('en'),
      );
      final button = find.byKey(
        const ValueKey<String>('shopping-affiliate-basket-btn'),
      );
      final scrollable = find
          .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(button, 200, scrollable: scrollable);
      await tester.pump();
      expect(button, findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(button);
      await tester.pump();

      expect(chat.sent, hasLength(1));
      expect(chat.sent.single, contains('Amazon & SHEIN'));
      expect(chat.sent.single, contains('لبن'));
      expect(chat.sent.single, contains('أرز'));
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ShoppingListView)),
      );
      expect(container.read(shellNavigationProvider), ShellTab.chat);

      final learnMore = find.byKey(
        const ValueKey<String>('shopping-affiliate-learn-more-btn'),
      );
      await tester.ensureVisible(learnMore);
      await tester.pump();
      await tester.tap(learnMore);
      await tester.pump();
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('hides card when there are no outstanding items', (
      tester,
    ) async {
      await pumpShopping(
        tester,
        items: <ShoppingItem>[_item('1', 'لبن', bought: true)],
      );
      expect(find.byType(AffiliateBasketCard), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
