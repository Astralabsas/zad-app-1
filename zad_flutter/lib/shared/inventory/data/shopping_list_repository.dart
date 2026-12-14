/// The shopping list, offline first — and the one place the app adds a line
/// on its own.
///
/// Automatic additions are the risky part, so the rules are narrow and stated
/// here rather than spread through a screen:
///
/// * it only ever **adds**, never edits or removes a line somebody put there;
/// * it adds a name at most once, because `zad_shopping_list` has no column
///   saying where a line came from, so a duplicate is indistinguishable from
///   the customer having asked for two — and an open line for the same stock
///   under another brand counts (`product_family.dart`);
/// * what was just ticked as bought does not come back for running low, only
///   for running out: one box bought can still be under the threshold;
/// * a line already bought does not block a new one — running out again after
///   shopping is the normal case, not a duplicate;
/// * and it is idempotent, so running it on every pantry refresh cannot grow
///   the list.
///
/// Two more, from the owner's phone (2026-09-28: «لما أزود المية مبتتلغيش»):
///
/// * a line this added goes away on its own once the pantry is no longer
///   short of it — restocking the water used to leave «مياه» on the list;
/// * a line this added and the customer then deleted stays deleted until the
///   pantry recovers. Before, the next pantry refresh saw the water still out
///   and put it straight back, so it could not be cancelled at all.
///
/// Both need to know which lines were automatic, which the table cannot say,
/// so the device remembers it (`marks`); a line typed by the customer is
/// never touched by either rule.
///
/// That last one matters more than it looks. The Kotlin app has no automatic
/// path at all — every `addShoppingItem` call site is a button — so this is
/// new behaviour, and new automatic writes are exactly what
/// `detectSubscriptions()` had to be walked back for.
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:uuid/uuid.dart';
import 'package:zad/core/data/commit_my_intent.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/data/sync/outbox.dart';
import 'package:zad/core/data/sync/outbox_entry.dart';
import 'package:zad/shared/inventory/data/inventory_remote.dart';
import 'package:zad/shared/inventory/domain/product_family.dart';
import 'package:zad/shared/inventory/domain/shopping_item.dart';
import 'package:zad/shared/inventory/domain/shortage.dart';

/// Holds the shopping list.
class ShoppingListRepository {
  /// Creates a repository.
  const new({
    required Box<String> cache,
    required ShoppingListRemote remote,
    required Outbox Function() outbox,
    required String Function() newId,
    required String? Function() signedInUserId,
    Box<String>? marks,
    Future<void> Function(
      String kind,
      String clientEventId,
      Map<String, dynamic> payload,
    )?
    door,
  }) : _door = door,
       _marks = marks,
       _cache = cache,
       _remote = remote,
       _outbox = outbox,
       _newId = newId,
       _signedInUserId = signedInUserId;

  final Box<String> _cache;
  final ShoppingListRemote _remote;
  final Outbox Function() _outbox;
  final String Function() _newId;
  final String? Function() _signedInUserId;

  /// Sends one intent through the door (`zad_commit_my_intent`). Null: lines
  /// are upserted straight into the table, as before.
  final Future<void> Function(
    String kind,
    String clientEventId,
    Map<String, dynamic> payload,
  )?
  _door;

  /// Payload key marking a queued write that goes through the door; never
  /// sent to the table.
  static const String _doorKey = 'door';

  /// Which lines were added by [addShortages], and which of those the
  /// customer deleted. Null: nothing is remembered, as before.
  final Box<String>? _marks;

  static const String _autoPrefix = 'shopping_auto_line:';
  static const String _dismissedPrefix = 'shopping_auto_dismissed:';
  static const String _tickPrefix = 'shopping_tick:';
  static const String _boughtPrefix = 'shopping_bought:';

  /// How long a tick keeps its stock off the list for running low.
  static const Duration boughtGrace = Duration(days: 2);

  /// What two lines or rows are one need under: the stock, else the name.
  static String needKey(String itemName) =>
      productFamilyOf(itemName) ?? shortageKey(itemName);

  /// Remembers that ticking [lines] — one need — put [quantity] on pantry row
  /// [rowId] [at].
  Future<void> rememberTick(
    List<ShoppingItem> lines, {
    required String rowId,
    required int quantity,
    required DateTime at,
  }) async {
    final tick = jsonEncode(<String, dynamic>{
      'row': rowId,
      'qty': quantity,
      'lines': <String>[for (final l in lines) l.id],
      'need': needKey(lines.first.itemName),
    });
    for (final line in lines) {
      await _marks?.put('$_tickPrefix${line.id}', tick);
    }
    await _marks?.put(
      '$_boughtPrefix${needKey(lines.first.itemName)}',
      at.toUtc().toIso8601String(),
    );
    // Told to the server too: the receipt that follows closes the line
    // without stocking it again (`stocked_at`, 20261208000200).
    await _stamp(lines.first.id, at);
  }

  /// Sends [lineId] with when its tick moved the pantry, or that it no longer
  /// does. On one line of a need: one purchase, one stock entry.
  Future<void> _stamp(String lineId, DateTime? at) async {
    final line = _read(_cache.get(lineId) ?? '');
    if (line == null) return;
    await _outbox().enqueue(
      id: 'shopping:$lineId',
      kind: OutboxKind.upsertShoppingItem,
      payload: <String, dynamic>{
        ...line.toUpsertJson(),
        'stocked_at': at?.toUtc().toIso8601String(),
      },
    );
  }

  /// Whether ticking [lineId] already moved the pantry.
  bool wasStocked(String lineId) => _marks?.get('$_tickPrefix$lineId') != null;

  /// What ticking [lineId] and the lines bought with it put in the pantry,
  /// forgotten as it is read so it is taken back once; null when nothing.
  Future<({String rowId, int quantity})?> takeTick(String lineId) async {
    final raw = _marks?.get('$_tickPrefix$lineId');
    if (raw == null) return null;
    final tick = jsonDecode(raw) as Map<String, dynamic>;
    await _marks!.deleteAll(<String>[
      for (final id in tick['lines'] as List<dynamic>) '$_tickPrefix$id',
      '$_boughtPrefix${tick['need']}',
    ]);
    await _stamp((tick['lines'] as List<dynamic>).first as String, null);
    return (rowId: tick['row'] as String, quantity: tick['qty'] as int);
  }

  bool _justBought(String itemName, DateTime? now) {
    final raw = _marks?.get('$_boughtPrefix${needKey(itemName)}');
    final bought = raw == null ? null : DateTime.tryParse(raw);
    return bought != null &&
        now != null &&
        now.toUtc().difference(bought) < boughtGrace;
  }

  /// The key two lines are considered the same under.
  ///
  /// Whitespace-folded and case-insensitive, and nothing more. Arabic
  /// normalisation — أ/ا, ة/ه, stripping diacritics — is deliberately not done
  /// here: it would make "بنّ" and "بن" the same line, and those are coffee
  /// and a son. The pantry name and the list name come from the same places
  /// (the scanner, the customer), so an exact fold catches the real case.
  static String shortageKey(String itemName) =>
      itemName.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  /// Everything on the device, newest first.
  List<ShoppingItem> cached() {
    final items = <ShoppingItem>[];
    for (final raw in _cache.values) {
      final item = _read(raw);
      if (item != null) items.add(item);
    }
    return items..sort((a, b) {
      final at = a.createdAt;
      final bt = b.createdAt;
      if (at == null || bt == null) return a.itemName.compareTo(b.itemName);
      return bt.compareTo(at);
    });
  }

  /// The lines still to buy.
  List<ShoppingItem> outstanding() =>
      cached().where((i) => i.isOutstanding).toList();

  /// Asks the server and replaces what it answered for, keeping queued lines.
  Future<List<ShoppingItem>> refresh() async {
    final rows = await _remote.fetchAll(userId: _requireUserId());
    final server = rows
        .map(ShoppingItem.fromJson)
        .map((i) => i.markPending(pending: false))
        .toList();
    final serverIds = server.map((i) => i.id).toSet();

    final stale = cached()
        .where((i) => !i.isPending && !serverIds.contains(i.id))
        .map((i) => i.id);
    await _cache.deleteAll(stale);

    await _cache.putAll(<String, String>{
      for (final item in server) item.id: jsonEncode(item.toCacheJson()),
    });

    return cached();
  }

  /// Adds a line the customer asked for.
  Future<ShoppingItem> add({
    required String itemName,
    int quantity = 1,
    double estimatedPrice = 0,
    ShoppingPriority priority = ShoppingPriority.medium,
    String? store,
    DateTime? at,
  }) async {
    final item = ShoppingItem(
      id: _newId(),
      userId: _requireUserId(),
      itemName: itemName.trim(),
      quantity: quantity,
      estimatedPrice: estimatedPrice,
      priority: priority,
      store: store,
      createdAt: at,
      isPending: true,
    );
    await _save(item, door: 'added');
    return item;
  }

  /// Stores a price estimate on a line, so it is not asked for again —
  /// Kotlin's `persistEstimatedPrice`.
  Future<ShoppingItem?> setEstimatedPrice(String id, double price) async {
    final current = _read(_cache.get(id) ?? '');
    if (current == null) return null;
    final next = current
        .copyWith(estimatedPrice: price)
        .markPending(pending: true);
    await _save(next);
    return next;
  }

  /// Ticks a line off, or back on.
  Future<ShoppingItem?> setPurchased(
    String id, {
    required bool purchased,
  }) async {
    final current = _read(_cache.get(id) ?? '');
    if (current == null) return null;

    final next = current
        .copyWith(isPurchased: purchased)
        .markPending(pending: true);
    await _save(next, door: 'checked');
    return next;
  }

  /// Removes a line.
  ///
  /// A line [addShortages] put there is remembered as declined, so the next
  /// pantry refresh does not add it straight back.
  Future<void> remove(String id) async {
    final autoKey = _marks?.get('$_autoPrefix$id');
    if (autoKey != null) {
      await _marks!.delete('$_autoPrefix$id');
      await _marks.put('$_dismissedPrefix$autoKey', '1');
    }
    await _drop(id);
  }

  Future<void> _drop(String id) async {
    if (_read(_cache.get(id) ?? '') == null) return;

    await _cache.delete(id);
    await _outbox().enqueue(
      id: 'shopping_delete:$id',
      kind: OutboxKind.deleteShoppingItem,
      payload: <String, dynamic>{'id': id},
    );
  }

  /// Puts everything that has run out onto the list, once each.
  ///
  /// Returns the lines it actually added, which is what a screen should
  /// report — "added 3" is worth saying, "added 0" is worth saying nothing
  /// about.
  Future<List<ShoppingItem>> addShortages(
    List<Shortage> shortages, {
    DateTime? at,
  }) async {
    await _settleAutomatic(shortages);
    final marks = _marks;
    // By need, so «ماء إيلان» already on the list is «مياه» on the list.
    final taken = outstanding().map((i) => needKey(i.itemName)).toSet();
    final added = <ShoppingItem>[];

    for (final shortage in shortages) {
      final key = shortageKey(shortage.item.itemName);
      // Guards against both the existing list and two shortages in the same
      // batch resolving to one name.
      final need = needKey(shortage.item.itemName);
      if (key.isEmpty || taken.contains(need)) continue;
      if (marks?.get('$_dismissedPrefix$key') != null) continue;
      if (shortage.reason == ShortageReason.runningLow &&
          _justBought(shortage.item.itemName, at)) {
        continue;
      }
      taken.add(need);

      final item = await add(
        itemName: shortage.item.itemName,
        priority: shortage.priority,
        at: at,
      );
      await marks?.put('$_autoPrefix${item.id}', key);
      added.add(item);
    }

    return added;
  }

  /// Takes back what the pantry no longer needs, and forgets a decline once
  /// the pantry has recovered — running out again later is a new shortage.
  Future<void> _settleAutomatic(List<Shortage> shortages) async {
    final marks = _marks;
    if (marks == null) return;
    final short = <String>{
      for (final s in shortages) shortageKey(s.item.itemName),
    };
    for (final markKey in marks.keys.whereType<String>().toList()) {
      if (markKey.startsWith(_dismissedPrefix)) {
        final key = markKey.substring(_dismissedPrefix.length);
        if (!short.contains(key)) await marks.delete(markKey);
        continue;
      }
      if (!markKey.startsWith(_autoPrefix)) continue;
      final id = markKey.substring(_autoPrefix.length);
      final line = _read(_cache.get(id) ?? '');
      // Gone, or bought: nothing left to take back.
      if (line == null || !line.isOutstanding) {
        await marks.delete(markKey);
        continue;
      }
      if (!short.contains(marks.get(markKey))) {
        await marks.delete(markKey);
        await _drop(id);
      }
    }
  }

  /// Sends one queued write.
  Future<void> sendQueued(OutboxEntry entry) async {
    final mode = entry.payload[_doorKey];
    final row = <String, dynamic>{...entry.payload}..remove(_doorKey);
    final door = _door;
    if (mode != null && door != null) {
      final id = row['id'] as String;
      // Both steps are idempotent, so a tick that overtook its unsent add
      // (the outbox keeps one entry per line) still finds the row.
      await door('shopping.item_added', 'shopping-add:$id', row);
      if (mode == 'checked') {
        await door('shopping.item_checked', _newId(), <String, dynamic>{
          'id': id,
          'checked': row['is_purchased'],
        });
      }
      final cached = _read(_cache.get(id) ?? '');
      if (cached != null) {
        await _cache.put(
          id,
          jsonEncode(cached.markPending(pending: false).toCacheJson()),
        );
      }
      return;
    }
    final stored = await _remote.upsertReturning(row);
    if (stored == null) return;

    final confirmed = ShoppingItem.fromJson(stored).markPending(pending: false);
    await _cache.put(confirmed.id, jsonEncode(confirmed.toCacheJson()));
  }

  /// Sends one queued delete.
  Future<void> sendQueuedDelete(OutboxEntry entry) =>
      _remote.remove(entry.payload['id'] as String);

  /// Forgets the list. Called on sign-out.
  Future<void> clear() async {
    await _cache.clear();
    final marks = _marks;
    if (marks == null) return;
    await marks.deleteAll(
      marks.keys.whereType<String>().where(
        (k) =>
            k.startsWith(_autoPrefix) ||
            k.startsWith(_dismissedPrefix) ||
            k.startsWith(_tickPrefix) ||
            k.startsWith(_boughtPrefix),
      ),
    );
  }

  Future<void> _save(ShoppingItem item, {String? door}) async {
    await _cache.put(item.id, jsonEncode(item.toCacheJson()));
    await _outbox().enqueue(
      id: 'shopping:${item.id}',
      kind: OutboxKind.upsertShoppingItem,
      payload: <String, dynamic>{
        ...item.toUpsertJson(),
        _doorKey: ?door,
      },
    );
  }

  static ShoppingItem? _read(String raw) {
    if (raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      return ShoppingItem.fromJson(Map<String, dynamic>.from(decoded));
    } on Object {
      return null;
    }
  }

  String _requireUserId() {
    final id = _signedInUserId();
    if (id == null || id.isEmpty) {
      throw StateError('no signed-in user to write a shopping line for');
    }
    return id;
  }
}

/// The shopping list, offline first.
final Provider<ShoppingListRepository> shoppingListRepositoryProvider =
    Provider<ShoppingListRepository>((ref) {
      final store = ref.watch(localStoreProvider);
      return ShoppingListRepository(
        cache: store.shopping,
        remote: SupabaseShoppingListRemote(ref.watch(supabaseClientProvider)),
        outbox: () => ref.read(outboxProvider),
        newId: const Uuid().v4,
        signedInUserId: ref.watch(signedInUserIdProvider),
        marks: store.device,
        door: (kind, clientEventId, payload) async {
          await commitMyIntent(
            ref.read(supabaseClientProvider),
            kind: kind,
            clientEventId: clientEventId,
            payload: payload,
          );
        },
      );
    });
