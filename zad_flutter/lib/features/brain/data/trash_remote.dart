/// What this account deleted in the last 30 days (`zad_trash`), and the way
/// back (`zad_trash_restore`). Row security scopes both to the owner.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/data/sync/sync_failure.dart';

/// One deleted row.
typedef TrashItem = ({int id, String table, String name, DateTime? at});

/// Reads one `zad_trash` row.
TrashItem trashItemFromRow(Map<String, dynamic> row) {
  final data = row['row_data'];
  var name = '';
  if (data is Map) {
    // The same order as the brain's `trashLabel`.
    for (final k in <String>[
      'title',
      'name',
      'item_name',
      'note',
      'label',
      'merchant_name',
      'category',
    ]) {
      final v = data[k];
      if (v is String && v.trim().isNotEmpty) {
        name = v.trim();
        break;
      }
    }
  }
  return (
    id: (row['id'] as num).toInt(),
    table: '${row['table_name']}',
    name: name,
    at: DateTime.tryParse('${row['deleted_at']}')?.toLocal(),
  );
}

/// The reads and the one write.
abstract interface class TrashRemote {
  /// Newest first; throws when the read fails.
  Future<List<TrashItem>> load();

  /// Puts one back; throws when the server refuses.
  Future<void> restore(int id);
}

/// Over Supabase.
class SupabaseTrashRemote implements TrashRemote {
  /// Creates the remote.
  const new(this._client);

  final SupabaseClient _client;

  @override
  Future<List<TrashItem>> load() async {
    final rows = await _client
        .from('zad_trash')
        .select('id, table_name, row_data, deleted_at')
        .filter('restored_at', 'is', null)
        // Forgetting a memory is a privacy act: it is not offered back.
        .neq('table_name', 'zad_memory')
        .order('deleted_at', ascending: false)
        .limit(100);
    return <TrashItem>[for (final r in rows) trashItemFromRow(r)];
  }

  @override
  Future<void> restore(int id) async {
    final answer = await _client.rpc<dynamic>(
      'zad_trash_restore',
      params: <String, dynamic>{'p_id': id},
    );
    if (answer is! Map || answer['ok'] != true) {
      throw ServerRefusal(
        'zad_trash_restore',
        '${answer is Map ? answer['error'] : 'unknown'}',
      );
    }
  }
}

/// The remote, replaceable in tests.
final Provider<TrashRemote> trashRemoteProvider = Provider<TrashRemote>(
  (ref) => SupabaseTrashRemote(ref.watch(supabaseClientProvider)),
);
