// The grocery question after a purchase («ضيف إيه للمخزون؟»): a pantry chip
// adds one of that item and keeps the dialog open, the field adds a new item,
// and «تم» closes the question and remembers that this purchase was asked.

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/data/sync/outbox.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/home/presentation/grocery_purchase_prompt.dart';
import 'package:zad/shared/inventory/application/pantry_controller.dart';
import 'package:zad/shared/inventory/data/consumption_observations.dart';
import 'package:zad/shared/inventory/data/inventory_remote.dart';
import 'package:zad/shared/inventory/data/inventory_repository.dart';
import 'package:zad/shared/inventory/data/shopping_list_repository.dart';
import 'package:zad/shared/market/application/shown_currency.dart';
import 'package:zad/shared/transactions/application/transactions_controller.dart';
import 'package:zad/shared/transactions/domain/transaction.dart';

import '../../../support/quiet_household.dart';
import '../../../support/tap_app.dart';

final ZadL10n _l = lookupZadL10n(const Locale('ar'));

/// The server side of the pantry: nothing is fetched, writes stay queued.
class _Pantry implements InventoryRemote {
  @override
  Future<Map<String, dynamic>> commitMyIntent({
    required String kind,
    required String clientEventId,
    required Map<String, dynamic> payload,
    required DateTime occurredAt,
  }) => throw UnimplementedError('commitMyIntent');

  @override
  Future<Map<String, dynamic>?> fetchOne(String id) async => null;

  @override
  Future<List<Map<String, dynamic>>> fetchAll() async =>
      <Map<String, dynamic>>[];

  @override
  Future<Map<String, dynamic>?> upsertReturning(
    Map<String, dynamic> row,
  ) async => row;

  @override
  Future<void> remove(String id) async {}
}

class _Shopping implements ShoppingListRemote {
  @override
  Future<List<Map<String, dynamic>>> fetchAll({required String userId}) async =>
      <Map<String, dynamic>>[];

  @override
  Future<Map<String, dynamic>?> upsertReturning(
    Map<String, dynamic> row,
  ) async => row;

  @override
  Future<void> remove(String id) async {}
}

class _Readings implements ObservationRemote {
  @override
  Future<Object?> record({
    required String userId,
    required String item,
    required num quantity,
    required String source,
  }) async => <String, dynamic>{'samples': 0};
}

/// No transactions beyond the purchase under test.
class _QuietTx extends TransactionsController {
  @override
  TransactionsView build() => const TransactionsView();
}

void main() {
  late Box<String> device;
  late InventoryRepository pantry;
  late ZadTransaction purchase;
  late List<Override> overrides;

  setUp(() async {
    Hive.init('unused');
    Future<Box<String>> open(String name) =>
        Hive.openBox<String>(name, bytes: Uint8List(0));
    final now = DateTime.utc(2027, 1, 2, 9);
    final inventoryBox = await open('inventory');
    final shoppingBox = await open('shopping');
    final outboxBox = await open('outbox');
    device = await open('device');
    late final Outbox outbox;
    outbox = Outbox(box: outboxBox, send: (_) async {}, clock: () => now);
    String? userId() => 'user-1';
    var ids = 0;
    pantry = InventoryRepository(
      cache: inventoryBox,
      remote: _Pantry(),
      outbox: () => outbox,
      newId: () => 'p${ids++}',
      signedInUserId: userId,
    );
    // Rice already in the pantry: the chip under test.
    await pantry.add(itemName: 'أرز', quantity: 2);

    purchase = ZadTransaction.expense(
      id: 'tx1',
      userId: 'user-1',
      amount: 250,
      title: 'بقالة',
      createdAt: now,
      wallet: Wallet.card,
      category: 'البقالة',
      merchantName: 'كارفور',
    );
    final store = ZadLocalStore(
      outbox: outboxBox,
      transactions: await open('transactions'),
      documents: await open('documents'),
      chat: await open('chat'),
      inventory: inventoryBox,
      shopping: shoppingBox,
      pharmacy: await open('pharmacy'),
      subscriptions: await open('subscriptions'),
      device: device,
    );
    overrides = <Override>[
      localStoreProvider.overrideWithValue(store),
      supabaseClientProvider.overrideWithValue(quietSupabase),
      inventoryRepositoryProvider.overrideWithValue(pantry),
      shoppingListRepositoryProvider.overrideWithValue(
        ShoppingListRepository(
          cache: shoppingBox,
          remote: _Shopping(),
          outbox: () => outbox,
          newId: () => 's${ids++}',
          signedInUserId: userId,
        ),
      ),
      consumptionObservationsProvider.overrideWithValue(
        ConsumptionObservations(
          remote: _Readings(),
          outbox: () => outbox,
          newId: () => 'o${ids++}',
          signedInUserId: userId,
        ),
      ),
      pantryControllerProvider.overrideWith(
        () => QuietPantry(PantryView(items: pantry.cached())),
      ),
      transactionsControllerProvider.overrideWith(_QuietTx.new),
      shownCurrencyProvider.overrideWithValue(''),
    ];
  });

  tearDown(() async {
    await Hive.close();
  });

  /// Pumps the host, then raises the question for [purchase] the way the
  /// transactions listener does.
  Future<ProviderContainer> askAboutPurchase(WidgetTester tester) async {
    await pumpTapApp(
      tester,
      const Scaffold(body: GroceryPurchasePromptHost()),
      overrides: overrides,
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(GroceryPurchasePromptHost)),
    );
    container.read(groceryPurchasePromptProvider.notifier).state = purchase;
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    return container;
  }

  testWidgets('a pantry chip adds one of that item and keeps the question '
      'open', (tester) async {
    await askAboutPurchase(tester);
    await tester.tap(find.widgetWithText(ActionChip, 'أرز'));
    await tester.pumpAndSettle();

    expect(pantry.cached().single.quantity, 3);
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text(_l.groceryAdded(1)), findsOneWidget);
  });

  testWidgets('the field adds a new item and clears itself', (tester) async {
    await askAboutPurchase(tester);
    await tester.enterText(find.byType(TextField), 'زيت');
    await tester.tap(find.byTooltip(_l.commonAdd));
    await tester.pumpAndSettle();

    final added = pantry.cached().singleWhere((i) => i.itemName == 'زيت');
    expect(added.quantity, 1);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      '',
    );
  });

  testWidgets('تم closes the question and remembers this purchase', (
    tester,
  ) async {
    final container = await askAboutPurchase(tester);
    await tester.tap(find.widgetWithText(TextButton, _l.commonDone));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
    expect(container.read(groceryPurchasePromptProvider), isNull);
    expect(device.get('grocery_prompted_tx_ids'), 'tx1');
  });
}
