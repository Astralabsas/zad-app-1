/// The server side of the private space: opaque rows, the owner's only.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/core/data/providers.dart';

/// One stored row. The blob is ciphertext; the server knows nothing else.
typedef PrivateRow = ({String id, String blob});

/// Reads and writes the rows.
abstract interface class PrivateRowsRemote {
  /// Every row of the signed-in account.
  Future<List<PrivateRow>> fetch();

  /// Writes [row], replacing the one with its id.
  Future<void> put(PrivateRow row);

  /// Removes one row.
  Future<void> delete(String id);

  /// Removes every row of the account.
  Future<void> deleteAll();
}

/// `zad_private_rows`, behind its owner-only RLS. Not through the one door:
/// the door logs what it writes into the event book, and there is nothing
/// here the server may read or keep.
class SupabasePrivateRows implements PrivateRowsRemote {
  /// Creates it.
  const new(this._client);

  final SupabaseClient _client;

  static const int _page = 500;

  String get _uid => _client.auth.currentUser!.id;

  @override
  Future<List<PrivateRow>> fetch() async {
    final out = <PrivateRow>[];
    for (var from = 0; ; from += _page) {
      final rows = await _client
          .from('zad_private_rows')
          .select('id, blob')
          .eq('user_id', _uid)
          .order('created_at')
          .order('id')
          .range(from, from + _page - 1);
      for (final r in rows) {
        out.add((id: r['id'] as String, blob: r['blob'] as String));
      }
      if (rows.length < _page) return out;
    }
  }

  @override
  Future<void> put(PrivateRow row) async {
    await _client.from('zad_private_rows').upsert(<String, dynamic>{
      'id': row.id,
      'user_id': _uid,
      'blob': row.blob,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  @override
  Future<void> delete(String id) async {
    await _client.from('zad_private_rows').delete().eq('id', id);
  }

  @override
  Future<void> deleteAll() async {
    await _client.from('zad_private_rows').delete().eq('user_id', _uid);
  }
}

/// The rows.
final privateRowsRemoteProvider = Provider<PrivateRowsRemote>(
  (ref) => SupabasePrivateRows(ref.watch(supabaseClientProvider)),
);
