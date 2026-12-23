/// The brands and one-off items the home told Zad about
/// (`zad_item_preferences`), and the way to forget one.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/data/sync/sync_failure.dart';

/// One saved preference; `kind` is `preferred_brand`, `rejected_brand` or
/// `accidental`, and only the first two have a brand.
typedef ItemPreference = ({String id, String item, String kind, String brand});

/// The read and the write.
abstract interface class ItemPreferencesRemote {
  /// Newest first; throws when the read fails.
  Future<List<ItemPreference>> load();

  /// Forgets one; throws when the server refuses.
  Future<void> clear(String id);
}

/// Over Supabase.
class SupabaseItemPreferencesRemote implements ItemPreferencesRemote {
  /// Creates the remote.
  const new(this._client);

  final SupabaseClient _client;

  @override
  Future<List<ItemPreference>> load() async {
    final rows = await _client
        .from('zad_item_preferences')
        .select('id, item_name, kind, brand')
        .order('created_at', ascending: false)
        .limit(100);
    return <ItemPreference>[
      for (final r in rows)
        (
          id: r['id'] as String,
          item: r['item_name'] as String,
          kind: r['kind'] as String,
          brand: (r['brand'] as String?) ?? '',
        ),
    ];
  }

  @override
  Future<void> clear(String id) async {
    final answer = await _client.rpc<dynamic>(
      'zad_clear_item_preference',
      params: <String, dynamic>{'p_id': id},
    );
    if (answer is! Map || answer['ok'] != true) {
      throw const ServerRefusal('zad_clear_item_preference', 'not_found');
    }
  }
}

/// The remote, replaceable in tests.
final Provider<ItemPreferencesRemote> itemPreferencesRemoteProvider =
    Provider<ItemPreferencesRemote>(
      (ref) => SupabaseItemPreferencesRemote(ref.watch(supabaseClientProvider)),
    );
