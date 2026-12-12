/// What the home is short of (pantry shortages, then the shopping list), as
/// the cards of the merged shopping block (home_shop_block.dart) show them.
///
/// The photo of a need is of the item, not of a product on sale («زيت» shows
/// oil, owner 2026-11-09). Its link is the account's own tagged Amazon search.
///
/// What is particular to this customer comes from the server
/// (`amazon-creators-search`, `recommendations`): what their own consumption
/// says will run out soon, and what they said they like or do not want. With
/// no answer the cards are the pantry and the list alone.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/edge_client.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/l10n/app_language.dart';
import 'package:zad/shared/inventory/application/pantry_controller.dart';
import 'package:zad/shared/inventory/application/shopping_controller.dart';
import 'package:zad/shared/inventory/domain/product_family.dart';

/// One card: what is needed and why.
typedef AmazonNeed = ({String name, String reason});

/// How many cards the row holds.
const int kAmazonNeedsShown = 10;

String _key(String raw) => raw
    .trim()
    .toLowerCase()
    .replaceAll(RegExp('[أإآ]'), 'ا') // l10n: data
    .replaceAll('ة', 'ه') // l10n: data
    .replaceAll('ى', 'ي') // l10n: data
    .replaceAll(RegExp(r'\s+'), ' ');

/// The server's answer about this customer: `soon` will run out, `avoid` they
/// do not want suggested, `liked` they like.
typedef AmazonHints = ({
  List<String> soon,
  Set<String> avoid,
  Set<String> liked,
});

const AmazonHints _noHints = (
  soon: <String>[],
  avoid: <String>{},
  liked: <String>{},
);

/// The raw `recommendations` answer; null signed out or on any failure. A test
/// replaces it.
final Provider<Future<Object?> Function()> amazonHintsCallProvider =
    Provider<Future<Object?> Function()>((ref) {
      return () async {
        try {
          final client = ref.read(supabaseClientProvider);
          if (client.auth.currentUser == null) return null;
          final response = await invokeEdge(
            client,
            'amazon-creators-search',
            body: const <String, dynamic>{'action': 'recommendations'},
          );
          return response.data;
        } on Object catch (e) {
          debugPrint('amazon hints failed: $e');
          return null;
        }
      };
    });

/// [raw] as hints; anything unexpected is no hint.
AmazonHints amazonHintsFrom(Object? raw) {
  if (raw is! Map) return _noHints;
  Iterable<String> names(Object? list) =>
      list is List ? list.whereType<String>() : const <String>[];
  final items = raw['items'];
  return (
    soon: <String>[
      if (items is List)
        for (final i in items)
          if (i is Map && i['kind'] == 'soon' && i['name'] is String)
            i['name'] as String,
    ],
    avoid: <String>{for (final n in names(raw['avoid'])) _key(n)},
    liked: <String>{for (final n in names(raw['liked'])) _key(n)},
  );
}

/// Read again when the pantry or the list gains or loses a line.
final FutureProvider<AmazonHints> amazonHintsProvider =
    FutureProvider.autoDispose<AmazonHints>((ref) async {
      ref
        ..watch(pantryControllerProvider.select((v) => v.items.length))
        ..watch(shoppingControllerProvider.select((v) => v.items.length));
      return amazonHintsFrom(await ref.watch(amazonHintsCallProvider)());
    });

/// What the home is short of, most urgent first: stocks that ran out, then
/// what is about to (`soon`), then stocks running low (per stock,
/// not per brand — product_family.dart), then the unbought lines of the
/// shopping list. What the customer likes leads its group; a pantry item they
/// do not want is left out, a line they wrote on the list never is. Each name
/// once.
List<AmazonNeed> amazonNeeds(WidgetRef ref) {
  final stock = groupPantry(ref.watch(pantryControllerProvider).items);
  final shopping = ref.watch(shoppingControllerProvider).items;
  final l10n = ref.watch(zadL10nProvider);
  final hints = ref.watch(amazonHintsProvider).value ?? _noHints;
  final out = <AmazonNeed>[];
  final seen = <String>{};
  void add(String name, String reason) {
    final key = _key(name);
    if (key.isEmpty || !seen.add(key) || out.length >= kAmazonNeedsShown) {
      return;
    }
    out.add((name: name.trim(), reason: reason));
  }

  void addGroup(Iterable<String> names, String reason, {bool listed = false}) {
    final wanted = <String>[
      for (final n in names)
        if (listed || !hints.avoid.contains(_key(n))) n,
    ];
    for (final n in wanted) {
      if (hints.liked.contains(_key(n))) add(n, reason);
    }
    for (final n in wanted) {
      add(n, reason);
    }
  }

  addGroup(<String>[
    for (final g in stock)
      if (g.isShortOut) g.name,
  ], l10n.amazonOut);
  addGroup(hints.soon, l10n.amazonLow);
  addGroup(<String>[
    for (final g in stock)
      if (!g.isOut && g.isShortLow) g.name,
  ], l10n.amazonLow);
  addGroup(
    <String>[
      for (final s in shopping)
        if (!s.isPurchased) s.itemName,
    ],
    l10n.amazonOnList,
    listed: true,
  );
  return out;
}
