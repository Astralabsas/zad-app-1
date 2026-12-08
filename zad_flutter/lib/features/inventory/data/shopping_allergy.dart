/// Which open shopping lines match an allergy the home recorded, as the
/// brain reads it (`zad-brain`'s `shopping_allergy_flags`).
///
/// The matching is the server's alone; nothing here knows an allergen. A
/// warning only: no line is blocked, removed or moved. The last answer is
/// kept on the device so it still shows without a network, and a failed read
/// leaves it as it was.
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/edge_client.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/shared/inventory/application/shopping_controller.dart';

/// The server side.
abstract interface class ShoppingAllergyRemote {
  /// The allergen of every flagged open line, by the line's name.
  Future<Map<String, String>> fetch();
}

/// The real action.
class SupabaseShoppingAllergyRemote implements ShoppingAllergyRemote {
  /// Creates a remote over the app's providers.
  const new(this._ref);

  final Ref _ref;

  @override
  Future<Map<String, String>> fetch() async {
    final response = await invokeEdge(
      _ref.read(supabaseClientProvider),
      'zad-brain',
      body: <String, dynamic>{'action': 'shopping_allergy_flags'},
    );
    // Anything but a list is a failed read, never "no allergy".
    final flags = (response.data as Map)['flags'] as List<dynamic>;
    return <String, String>{
      for (final f in flags)
        (f as Map)['item_name'] as String: f['allergen'] as String,
    };
  }
}

/// The remote this app uses.
final shoppingAllergyRemoteProvider = Provider<ShoppingAllergyRemote>(
  SupabaseShoppingAllergyRemote.new,
);

/// The flags: the cached ones at once, then the server's.
class ShoppingAllergyFlags extends Notifier<Map<String, String>> {
  // In the documents box, which a sign-out empties: one account's allergies
  // must not show to the next.
  static const String _cacheKey = 'shopping_allergy_flags:v1';

  @override
  Map<String, String> build() {
    // Read again when the open lines change, including when a queued one
    // reaches the server.
    final open = ref.watch(
      shoppingControllerProvider.select(
        (v) => (<String>[
          for (final i in v.outstanding) '${i.itemName}\t${i.isPending}',
        ]..sort()).join('\n'),
      ),
    );
    if (open.isEmpty) return const <String, String>{};
    unawaited(_fetch(ref));
    return _cached();
  }

  Map<String, String> _cached() {
    try {
      final raw = ref.read(localStoreProvider).documents.get(_cacheKey);
      if (raw == null) return const <String, String>{};
      return Map<String, String>.from(jsonDecode(raw) as Map);
    } on Object {
      return const <String, String>{};
    }
  }

  // [asked] is this build's ref: unmounted once the lines move again, so a
  // late answer never overwrites a newer one.
  Future<void> _fetch(Ref asked) async {
    await Future<void>.value();
    if (!asked.mounted) return;
    try {
      final flags = await asked.read(shoppingAllergyRemoteProvider).fetch();
      if (!asked.mounted) return;
      state = flags;
      unawaited(
        asked
            .read(localStoreProvider)
            .documents
            .put(_cacheKey, jsonEncode(flags)),
      );
    } on Object catch (e) {
      debugPrint('shopping allergy flags kept from cache: $e');
    }
  }
}

/// The allergen of each flagged open line, by name.
final shoppingAllergyFlagsProvider =
    NotifierProvider<ShoppingAllergyFlags, Map<String, String>>(
      ShoppingAllergyFlags.new,
    );
