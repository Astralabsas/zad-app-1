/// The server side of the family vault: opaque rows, the family's adults only.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/shared/family_vault/data/vault_crypto.dart';

/// One sealed item as the server holds it.
typedef VaultRow = ({String id, String ct, String nonce});

/// Reads and writes the vault.
abstract interface class VaultRemote {
  /// Whether the switch is on for this account.
  Future<bool> enabled();

  /// The wrapped family key, or null when the family has no vault yet.
  Future<WrappedKey?> fetchKey(String familyId);

  /// Stores the wrapped key; [replace] is a new recovery code for a vault that
  /// exists.
  Future<void> putKey(String familyId, WrappedKey wrapped, {bool replace});

  /// Every item of the family.
  Future<List<VaultRow>> fetchItems(String familyId);

  /// Writes [row], replacing the one with its id.
  Future<void> putItem(String familyId, VaultRow row);

  /// Removes one item.
  Future<void> deleteItem(String id);
}

/// `zad_vault_keys` and `zad_vault_items` behind their RLS (adults of the
/// family, switch on). Not through the one door: the door logs what it writes
/// into the event book, and nothing here may be read or kept by the server.
class SupabaseVaultRemote implements VaultRemote {
  /// Creates it.
  const new(this._client);

  final SupabaseClient _client;

  @override
  Future<bool> enabled() async =>
      await _client.rpc<dynamic>(
        'zad_flag',
        params: <String, dynamic>{'p_key': 'family_vault'},
      ) ==
      true;

  @override
  Future<WrappedKey?> fetchKey(String familyId) async {
    final r = await _client
        .from('zad_vault_keys')
        .select()
        .eq('family_id', familyId)
        .maybeSingle();
    if (r == null) return null;
    return (
      ct: r['wrapped_key'] as String,
      nonce: r['wrap_nonce'] as String,
      salt: r['salt'] as String,
      kdf: VaultKdf(
        memoryKb: r['kdf_memory_kb'] as int,
        iterations: r['kdf_iterations'] as int,
        parallelism: r['kdf_parallelism'] as int,
      ),
    );
  }

  @override
  Future<void> putKey(
    String familyId,
    WrappedKey wrapped, {
    bool replace = false,
  }) async {
    final row = <String, dynamic>{
      'family_id': familyId,
      'wrapped_key': wrapped.ct,
      'wrap_nonce': wrapped.nonce,
      'salt': wrapped.salt,
      'kdf_memory_kb': wrapped.kdf.memoryKb,
      'kdf_iterations': wrapped.kdf.iterations,
      'kdf_parallelism': wrapped.kdf.parallelism,
    };
    if (replace) {
      await _client
          .from('zad_vault_keys')
          .update(row)
          .eq('family_id', familyId);
    } else {
      await _client.from('zad_vault_keys').insert(row);
    }
  }

  @override
  Future<List<VaultRow>> fetchItems(String familyId) async {
    final rows = await _client
        .from('zad_vault_items')
        .select('id, ct, nonce')
        .eq('family_id', familyId)
        .order('created_at')
        .limit(1000);
    return <VaultRow>[
      for (final r in rows)
        (
          id: r['id'] as String,
          ct: r['ct'] as String,
          nonce: r['nonce'] as String,
        ),
    ];
  }

  @override
  Future<void> putItem(String familyId, VaultRow row) async {
    await _client.from('zad_vault_items').upsert(<String, dynamic>{
      'id': row.id,
      'family_id': familyId,
      'ct': row.ct,
      'nonce': row.nonce,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  @override
  Future<void> deleteItem(String id) async {
    await _client.from('zad_vault_items').delete().eq('id', id);
  }
}

/// The vault's server.
final vaultRemoteProvider = Provider<VaultRemote>(
  (ref) => SupabaseVaultRemote(ref.watch(supabaseClientProvider)),
);
