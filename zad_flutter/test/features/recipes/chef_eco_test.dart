// The chef, tied into the rest of the house (E20b): the picks row built from
// the pantry, trends and the customer's likes; the missing chips that add to
// the shopping list; the secret chest; and «واقف في حاجة؟» on a cook-along
// step, with its wait scene, answer bubble and failure card.
//
// Controllers are recording fakes: a Hive write inside a widget test never
// completes under the fake clock.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/recipes/application/recipes_controller.dart';
import 'package:zad/features/recipes/domain/chef_picks.dart';
import 'package:zad/features/recipes/domain/recipe.dart';
import 'package:zad/features/recipes/presentation/chef_secret_chest.dart';
import 'package:zad/features/recipes/presentation/chef_step_ask.dart';
import 'package:zad/features/recipes/presentation/recipe_detail_screen.dart';
import 'package:zad/features/recipes/presentation/recipes_view.dart' as ui;
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/budget/application/budget_controller.dart';
import 'package:zad/shared/chat/application/chat_controller.dart';
import 'package:zad/shared/chat/domain/chat_message.dart';
import 'package:zad/shared/inventory/application/pantry_controller.dart';
import 'package:zad/shared/inventory/application/shopping_controller.dart';
import 'package:zad/shared/inventory/domain/inventory_item.dart';
import 'package:zad/shared/inventory/presentation/item_photo.dart';
import 'package:zad/shared/worlds/application/world_views.dart';

import '../../support/quiet_household.dart';

class _Recipes extends RecipesController {
  new(this.initial);

  final RecipesView initial;

  @override
  RecipesView build() => initial;

  @override
  List<String> toBuy(Recipe recipe) => recipe.missing;
}

class _Pantry extends PantryController {
  new(this.items);

  final List<InventoryItem> items;

  @override
  PantryView build() => PantryView(items: items);

  @override
  Future<void> refresh({bool force = false}) async {}
}

class _Shopping extends ShoppingController {
  final List<String> added = <String>[];

  @override
  ShoppingView build() => const ShoppingView();

  @override
  Future<void> refresh() async {}

  @override
  Future<void> add(
    String itemName, {
    int quantity = 1,
    double estimatedPrice = 0,
    String? store,
  }) async => added.add(itemName);
}

class _Budget extends BudgetController {
  @override
  BudgetView build() => const BudgetView();
}

/// A chat whose turn the test scripts.
class _FakeChat extends ChatController {
  final List<String> sent = <String>[];
  final List<String> retried = <String>[];
  int discarded = 0;
  bool _dropped = false;

  /// Completes the turn: what the chat holds when `send` returns.
  Completer<void> gate = Completer<void>();

  /// What the reply is; null = the turn fails.
  String? reply;

  @override
  ChatView build() => const ChatView();

  ChatMessage _msg(
    String id,
    String text, {
    required bool user,
    ChatStatus? s,
  }) => ChatMessage(
    id: id,
    text: text,
    isUser: user,
    createdAt: DateTime.utc(2026, 11, 30),
    status: s ?? ChatStatus.done,
  );

  @override
  Future<void> discardTurn() async {
    discarded++;
    _dropped = true;
    state = const ChatView();
  }

  @override
  Future<void> send(String raw, {bool viaVoice = false}) async {
    _dropped = false;
    sent.add(raw);
    final id = 'm${sent.length}';
    state = state.copyWith(
      messages: <ChatMessage>[
        ...state.messages,
        _msg(id, raw, user: true, s: ChatStatus.sending),
      ],
      isAwaitingReply: true,
    );
    await gate.future;
    if (_dropped) return;
    final answer = reply;
    state = state.copyWith(
      messages: <ChatMessage>[
        for (final m in state.messages)
          if (m.id == id)
            _msg(
              id,
              raw,
              user: true,
              s: answer == null ? ChatStatus.failed : null,
            )
          else
            m,
        if (answer != null) _msg('$id:reply', answer, user: false),
      ],
      isAwaitingReply: false,
    );
  }

  @override
  Future<void> retry(String messageId) async {
    retried.add(messageId);
    final text = state.messages.firstWhere((m) => m.id == messageId).text;
    state = state.copyWith(
      messages: state.messages.where((m) => m.id != messageId).toList(),
    );
    await send(text);
  }
}

InventoryItem _stock(String name, {DateTime? expires}) => InventoryItem(
  id: name,
  userId: 'u',
  itemName: name,
  quantity: 3,
  expiryDate: expires,
);

const Recipe _shakshuka = Recipe(
  name: 'شكشوكة',
  prepMinutes: 15,
  used: <String>['بيض', 'طماطم'],
  steps: <String>['قطّع الطماطم', 'شوّحها', 'قدّم'],
  fromInventory: true,
  chefSecret: 'رشة سكر على الطماطم بتكسر الحموضة',
);
const Recipe _pasta = Recipe(
  name: 'مكرونة بالصلصة',
  used: <String>['طماطم'],
  missing: <String>['مكرونة', 'جبنة'],
  steps: <String>['اسلق', 'قلّب'],
);
const Recipe _trending = Recipe(
  name: 'بيتزا الطاسة',
  trending: true,
  missing: <String>['عجين'],
);
const Recipe _liked = Recipe(name: 'فتة', missing: <String>['لحمة']);
const Recipe _plain = Recipe(name: 'سلطة', missing: <String>['خيار']);

void main() {
  setUpAll(() => ZadItemPhoto.loops = false);

  group('chefPicks', () {
    final today = DateTime.utc(2026, 11, 30);

    test('the strongest reason first, the server order within one', () {
      final picks = chefPicks(
        recipes: const <Recipe>[_plain, _liked, _trending, _pasta, _shakshuka],
        pantry: <InventoryItem>[
          _stock('طماطم', expires: DateTime.utc(2026, 12, 2)),
          _stock('بيض'),
        ],
        today: today,
        trends: const <String>['خيار'],
        ratings: const <String, bool>{'فتة': true},
      );
      expect(picks.map((p) => p.recipe.name), <String>[
        // Both use the tomatoes that expire in two days.
        'مكرونة بالصلصة',
        'شكشوكة',
        // The cucumber is what households are buying today.
        'سلطة',
        'بيتزا الطاسة',
        'فتة',
      ]);
      expect(picks.map((p) => p.reason), <ChefPickReason>[
        ChefPickReason.expiring,
        ChefPickReason.expiring,
        ChefPickReason.trendItem,
        ChefPickReason.trending,
        ChefPickReason.liked,
      ]);
      expect(picks.first.names, <String>['طماطم']);
    });

    test('a disliked dish, a weekly day and the limit are left out', () {
      final picks = chefPicks(
        recipes: const <Recipe>[
          _shakshuka,
          Recipe(name: 'يوم ١', day: 1, fromInventory: true),
          _plain,
        ],
        pantry: const <InventoryItem>[],
        today: today,
        ratings: const <String, bool>{'شكشوكة': false},
        limit: 5,
      );
      expect(picks.map((p) => p.recipe.name), <String>['سلطة']);
      expect(picks.single.reason, ChefPickReason.plain);
    });

    test('a pantry dish says what it uses', () {
      final picks = chefPicks(
        recipes: const <Recipe>[_shakshuka],
        pantry: <InventoryItem>[_stock('بيض')],
        today: today,
      );
      expect(picks.single.reason, ChefPickReason.pantry);
      expect(picks.single.names, <String>['بيض', 'طماطم']);
    });
  });

  group('the picks row and the sheet', () {
    late _Shopping shopping;

    Future<void> pump(
      WidgetTester tester, {
      required Widget home,
      List<InventoryItem> pantry = const <InventoryItem>[],
      RecipesView? view,
      Object? trends,
    }) async {
      shopping = _Shopping();
      tester.view.physicalSize = const Size(1080, 2400);
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ...quietOrbOverrides,
            recipesControllerProvider.overrideWith(
              () => _Recipes(view ?? const RecipesView()),
            ),
            pantryControllerProvider.overrideWith(() => _Pantry(pantry)),
            shoppingControllerProvider.overrideWith(() => shopping),
            budgetControllerProvider.overrideWith(_Budget.new),
            adsAllowedProvider.overrideWithValue(false),
            worldRpcProvider.overrideWithValue((fn, params) async {
              if (fn == 'zad_chef_trend_items') return trends ?? <Object>[];
              return null;
            }),
          ],
          child: MaterialApp(
            theme: ZadTheme.light(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: child!,
            ),
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(body: home),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    final answer = RecipesView(
      suggestions: ChefSuggestions(
        recipes: const <Recipe>[_shakshuka, _pasta],
        fetchedAt: DateTime.utc(2026, 11, 30),
        pantrySignature: pantrySignature(<InventoryItem>[
          _stock('بيض'),
          _stock('طماطم'),
        ]),
      ),
    );

    testWidgets('picks come from the pantry, the trend and the profile', (
      tester,
    ) async {
      await pump(
        tester,
        home: const ui.RecipesView(),
        view: answer,
        pantry: <InventoryItem>[
          _stock('بيض'),
          _stock('طماطم', expires: DateTime.now().add(const Duration(days: 2))),
        ],
        trends: <Object>[
          <String, Object>{'item_key': 'جبنة', 'houses': 8},
        ],
      );
      expect(find.text('اختيارات الشيف'), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('chef-picks')), findsOneWidget);
      // Both dishes use the tomatoes that are about to spoil.
      expect(find.text('طماطم هيبوظ قريب، الحقه'), findsNWidgets(2));
      // And what is missing is on the card.
      expect(find.text('ناقص: مكرونة، جبنة'), findsOneWidget);
    });

    testWidgets('a trend names the item households are buying', (tester) async {
      await pump(
        tester,
        home: const ui.RecipesView(),
        view: answer,
        pantry: <InventoryItem>[_stock('بيض'), _stock('طماطم')],
        trends: <Object>[
          <String, Object>{'item_key': 'جبنة', 'houses': 8},
        ],
      );
      expect(find.text('الناس بتشتري جبنة النهارده'), findsOneWidget);
      expect(find.text('عندك بيض، طماطم'), findsOneWidget);
    });

    testWidgets('no trends and no profile: the picks still show', (
      tester,
    ) async {
      await pump(
        tester,
        home: const ui.RecipesView(),
        view: answer,
        pantry: <InventoryItem>[_stock('بيض'), _stock('طماطم')],
      );
      expect(find.text('اختيارات الشيف'), findsOneWidget);
      expect(find.textContaining('على مقاس عيلة'), findsNothing);
    });

    testWidgets('the missing chips add one item and show it is listed', (
      tester,
    ) async {
      await pump(tester, home: const RecipeDetailPage(recipe: _pasta));

      // The pantry item shows with its photo slot.
      expect(find.byType(ZadItemPhoto), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('chef-have-طماطم')),
        findsOneWidget,
      );

      await tester.tap(
        find.byKey(const ValueKey<String>('chef-missing-مكرونة')),
      );
      await tester.pump();
      expect(shopping.added, <String>['مكرونة']);
    });
  });

  group('the secret chest', () {
    testWidgets('is shut until tapped, then says the secret', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ZadTheme.light(),
          locale: const Locale('ar'),
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: const Scaffold(body: ChefSecretChest('رشة سكر')),
        ),
      );
      expect(find.text('اضغط وافتح سر الشيف'), findsOneWidget);
      expect(find.text('رشة سكر'), findsNothing);

      await tester.tap(
        find.byKey(const ValueKey<String>('recipe-chef-secret')),
      );
      await tester.pumpAndSettle();
      expect(find.text('رشة سكر'), findsOneWidget);
      expect(find.text('اضغط وافتح سر الشيف'), findsNothing);
    });

    testWidgets('with motion the lid swings over a short run', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ZadTheme.light(),
          locale: const Locale('ar'),
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          home: const Scaffold(body: ChefSecretChest('رشة سكر')),
        ),
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('recipe-chef-secret')),
      );
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();
      expect(find.text('رشة سكر'), findsOneWidget);
    });
  });

  group('«واقف في حاجة؟»', () {
    late _FakeChat chat;

    Future<void> pump(WidgetTester tester, {bool still = true}) async {
      chat = _FakeChat();
      tester.view.physicalSize = const Size(1080, 2400);
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            chatControllerProvider.overrideWith(() => chat),
            adsAllowedProvider.overrideWithValue(false),
          ],
          child: MaterialApp(
            theme: ZadTheme.light(),
            locale: const Locale('ar'),
            supportedLocales: ZadL10n.supportedLocales,
            localizationsDelegates: ZadL10n.localizationsDelegates,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: still),
              child: child!,
            ),
            home: const Scaffold(
              body: SingleChildScrollView(
                child: ChefStepAsk(
                  recipeName: 'شكشوكة',
                  step: 2,
                  stepText: 'شوّحها',
                ),
              ),
            ),
          ),
        ),
      );
    }

    Future<void> ask(WidgetTester tester) async {
      await tester.tap(find.text('واقف في حاجة؟'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey<String>('chef-stuck-field')),
        'الزيت مولّع',
      );
      await tester.tap(find.byKey(const ValueKey<String>('chef-stuck-send')));
      await tester.pump();
    }

    testWidgets('waits on a scene, then answers in a bubble', (tester) async {
      await pump(tester);
      await ask(tester);

      // The question carries the recipe, the step and the customer's words.
      expect(chat.sent, hasLength(1));
      expect(chat.sent.single, contains('شكشوكة'));
      expect(chat.sent.single, contains('الخطوة 2: شوّحها'));
      expect(chat.sent.single, contains('الزيت مولّع'));

      // Never a bare spinner: Zado's scene, a chef line, a way out.
      expect(
        find.byKey(const ValueKey<String>('chef-stuck-wait')),
        findsOneWidget,
      );
      expect(find.text('زادو بيقلّب الحلة وبيفكر…'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(
        find.byKey(const ValueKey<String>('chef-stuck-cancel')),
        findsOneWidget,
      );

      chat
        ..reply = 'نزّل النار وحط الطماطم بسرعة.'
        ..gate.complete();
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('chef-stuck-answer')),
        findsOneWidget,
      );
      expect(find.text('نزّل النار وحط الطماطم بسرعة.'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('chef-stuck-wait')),
        findsNothing,
      );

      await tester.tap(find.text('قفل'));
      await tester.pumpAndSettle();
      expect(find.text('واقف في حاجة؟'), findsOneWidget);
    });

    testWidgets('the chef lines rotate while the wait goes on', (tester) async {
      await pump(tester, still: false);
      await ask(tester);
      expect(find.text('زادو بيقلّب الحلة وبيفكر…'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 2700));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('بيدوّر في كراسة الشيف…'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey<String>('chef-stuck-cancel')));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('واقف في حاجة؟'), findsOneWidget);
    });

    testWidgets('cancel leaves the wait and ignores a late answer', (
      tester,
    ) async {
      await pump(tester);
      await ask(tester);

      await tester.tap(find.byKey(const ValueKey<String>('chef-stuck-cancel')));
      await tester.pumpAndSettle();
      expect(find.text('واقف في حاجة؟'), findsOneWidget);

      chat
        ..reply = 'متأخر'
        ..gate.complete();
      await tester.pumpAndSettle();
      expect(find.text('متأخر'), findsNothing);
      expect(find.text('واقف في حاجة؟'), findsOneWidget);
      // The turn was dropped, not left to land in the main chat.
      expect(chat.discarded, 1);
      expect(
        ProviderScope.containerOf(tester.element(find.byType(ChefStepAsk)))
            .read(chatControllerProvider)
            .messages,
        isEmpty,
      );
    });

    testWidgets('a failure is a card with a retry that then answers', (
      tester,
    ) async {
      await pump(tester);
      await ask(tester);

      chat.gate.complete();
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('chef-stuck-failed')),
        findsOneWidget,
      );
      expect(find.text('زادو مردّش المرة دي، جرّب تاني.'), findsOneWidget);

      chat
        ..gate = Completer<void>()
        ..reply = 'جرّب نار هادية.';
      await tester.tap(find.byKey(const ValueKey<String>('chef-stuck-retry')));
      await tester.pump();
      // Waiting again, on the scene — not on a spinner.
      expect(
        find.byKey(const ValueKey<String>('chef-stuck-wait')),
        findsOneWidget,
      );
      chat.gate.complete();
      await tester.pumpAndSettle();
      expect(chat.retried, <String>['m1']);
      expect(find.text('جرّب نار هادية.'), findsOneWidget);
    });

    testWidgets('a busy chat says so and can be closed', (tester) async {
      await pump(tester);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ChefStepAsk)),
      );
      // Another question is still being answered in the chat.
      unawaited(container.read(chatControllerProvider.notifier).send('سؤال'));
      await tester.pump();

      await ask(tester);
      expect(
        find.text('زادو لسه بيرد على سؤال تاني، استنى ثانية.'),
        findsOneWidget,
      );
      expect(chat.sent, <String>['سؤال']);

      await tester.tap(find.text('قفل'));
      await tester.pumpAndSettle();
      expect(find.text('واقف في حاجة؟'), findsOneWidget);
      chat.gate.complete();
      await tester.pumpAndSettle();
    });
  });
}
