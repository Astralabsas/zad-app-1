/// The shopping list's state.
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/shared/inventory/application/pantry_controller.dart';
import 'package:zad/shared/inventory/data/inventory_repository.dart';
import 'package:zad/shared/inventory/data/product_names_repository.dart';
import 'package:zad/shared/inventory/data/shopping_list_repository.dart';
import 'package:zad/shared/inventory/domain/inventory_item.dart';
import 'package:zad/shared/inventory/domain/product_family.dart';
import 'package:zad/shared/inventory/domain/receipt_intake.dart';
import 'package:zad/shared/inventory/domain/shopping_item.dart';

/// What the shopping list draws.
class ShoppingView {
  /// Creates a view.
  const new({
    this.items = const <ShoppingItem>[],
    this.isRefreshing = false,
    this.error,
  });

  /// Every line, newest first.
  final List<ShoppingItem> items;

  /// Whether a fetch is in flight.
  final bool isRefreshing;

  /// The last refresh failure.
  final Object? error;

  /// Lines still to buy, most urgent first.
  List<ShoppingItem> get outstanding =>
      items.where((i) => i.isOutstanding).toList()
        ..sort((a, b) => b.priority.index.compareTo(a.priority.index));

  /// Lines already bought.
  List<ShoppingItem> get bought => items.where((i) => i.isPurchased).toList();

  /// Whether there is nothing on the list at all.
  bool get isEmpty => items.isEmpty;
}

/// Whether [next] is the moment the list was finished: something was still to
/// buy, nothing is now, and it got there by a purchase — not by deleting the
/// last lines or by a refresh that arrived already done.
bool shoppingJustFinished(ShoppingView? previous, ShoppingView next) =>
    previous != null &&
    previous.outstanding.isNotEmpty &&
    next.outstanding.isEmpty &&
    next.bought.length > previous.bought.length;

/// Holds the shopping list.
class ShoppingController extends Notifier<ShoppingView> {
  bool _fetching = false;

  @override
  ShoppingView build() {
    final items = ref.read(shoppingListRepositoryProvider).cached();
    unawaited(Future<void>.microtask(() => ref.mounted ? refresh() : null));
    return ShoppingView(items: items);
  }

  /// Fetches.
  Future<void> refresh() async {
    if (_fetching || !ref.mounted) return;
    _fetching = true;
    state = ShoppingView(items: state.items, isRefreshing: true);

    try {
      final items = await ref.read(shoppingListRepositoryProvider).refresh();
      if (!ref.mounted) return;
      state = ShoppingView(items: items);
    } on Object catch (error) {
      if (!ref.mounted) return;
      state = ShoppingView(items: state.items, error: error);
    } finally {
      _fetching = false;
    }
  }

  /// Adds a line the customer typed — Kotlin's dialog also takes a price and
  /// a store.
  Future<void> add(
    String itemName, {
    int quantity = 1,
    double estimatedPrice = 0,
    String? store,
  }) async {
    // The name the home chose, as the server will write it.
    final name = householdProductNames(ref).canonical(itemName.trim());
    if (name.isEmpty) return;
    await ref
        .read(shoppingListRepositoryProvider)
        .add(
          itemName: name,
          quantity: quantity,
          estimatedPrice: estimatedPrice,
          store: (store?.trim().isEmpty ?? true) ? null : store!.trim(),
          at: ref.read(nowProvider)(),
        );
    _reload();
  }

  /// Keeps a price estimate on a line.
  Future<void> setEstimatedPrice(String id, double price) async {
    await ref.read(shoppingListRepositoryProvider).setEstimatedPrice(id, price);
    _reload();
  }

  /// Ticks a line off, or back on. Unticking also takes back what ticking
  /// put in the pantry.
  Future<void> toggle(String id, {required bool purchased}) async {
    await ref
        .read(shoppingListRepositoryProvider)
        .setPurchased(id, purchased: purchased);
    _reload();
    if (!purchased) await _takeBack(id);
  }

  /// The customer bought [ids]: ticks them, and puts what the pantry knows
  /// back in stock.
  Future<void> buy(List<String> ids) async {
    await Future.wait(<Future<void>>[
      for (final id in ids) toggle(id, purchased: true),
    ]);
    await _stockUp(ids);
  }

  /// One pantry addition per need among [ids] — a staple's several lines are
  /// one purchase, not one each. Only a row the pantry already holds is
  /// topped up: a line for something it never held stays a list line. Best
  /// effort: the tick stands either way.
  Future<void> _stockUp(List<String> ids) async {
    if (!ref.mounted) return;
    try {
      final shopping = ref.read(shoppingListRepositoryProvider);
      final pantry = ref.read(inventoryRepositoryProvider).cached();
      final stock = ref.read(pantryControllerProvider.notifier);
      final at = ref.read(nowProvider)();
      final needs = <String, List<ShoppingItem>>{};
      for (final line in shopping.cached()) {
        if (!ids.contains(line.id) ||
            !line.isPurchased ||
            shopping.wasStocked(line.id)) {
          continue;
        }
        (needs[ShoppingListRepository.needKey(line.itemName)] ??=
                <ShoppingItem>[])
            .add(line);
      }
      for (final lines in needs.values) {
        final row = _rowFor(lines.first.itemName, pantry);
        if (row == null) continue;
        final quantity = lines
            .map((l) => l.quantity < 1 ? 1 : l.quantity)
            .reduce((a, b) => a > b ? a : b);
        await shopping.rememberTick(
          lines,
          rowId: row.id,
          quantity: quantity,
          at: at,
        );
        await stock.restock(row.id, quantity);
      }
    } on Object {
      // The pantry could not be written; the customer's tick stays.
    }
  }

  Future<void> _takeBack(String id) async {
    if (!ref.mounted) return;
    try {
      final shopping = ref.read(shoppingListRepositoryProvider);
      final stock = ref.read(pantryControllerProvider.notifier);
      final tick = await shopping.takeTick(id);
      if (tick != null) await stock.adjust(tick.rowId, -tick.quantity);
    } on Object {
      // Left as it is; the pantry's − is there.
    }
  }

  /// The row a bought line tops up: the same name first, else the same stock
  /// under another brand, the fullest row of it.
  static InventoryItem? _rowFor(String name, List<InventoryItem> pantry) {
    final same = pantry.where((i) => sameItemName(i.itemName, name)).toList();
    final rows = same.isNotEmpty
        ? same
        : pantry.where((i) => sameProductFamily(i.itemName, name)).toList();
    if (rows.isEmpty) return null;
    return rows.reduce((a, b) => b.quantity > a.quantity ? b : a);
  }

  /// Reads the list again from the device — the pantry added to it.
  void reload() {
    try {
      _reload();
    } on Object {
      // No store to read (signed out, a test): the next refresh shows it.
    }
  }

  /// Removes a line.
  Future<void> remove(String id) async {
    await ref.read(shoppingListRepositoryProvider).remove(id);
    _reload();
  }

  void _reload() {
    if (!ref.mounted) return;
    state = ShoppingView(
      items: ref.read(shoppingListRepositoryProvider).cached(),
    );
  }
}

/// The shopping list.
final shoppingControllerProvider =
    NotifierProvider<ShoppingController, ShoppingView>(ShoppingController.new);
