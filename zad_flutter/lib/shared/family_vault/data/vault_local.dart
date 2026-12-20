/// What the phone keeps of the family vault: the family key in the keystore
/// (never anywhere else) and an encrypted copy of the items, so the vault
/// opens with no network. Sign-out wipes both.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/local/screen_cache.dart';
import 'package:zad/shared/bank/data/device_send_key.dart';
import 'package:zad/shared/family_vault/data/vault_remote.dart';

const String _index = 'vault:families';
String _keyName(String familyId) => 'zad_vault_key:$familyId';
String _okName(String familyId) => 'zad_vault_saved:$familyId';

/// The ciphertext copy of a family's items on this phone.
abstract interface class VaultLocalCopy {
  /// The saved items, or null when there is no copy.
  List<VaultRow>? read(String familyId);

  /// Replaces the copy.
  Future<void> write(String familyId, List<VaultRow> rows);

  /// Forgets the copy.
  Future<void> clear(String familyId);
}

/// The copy in [ScreenCache] (the documents box, keyed by account).
class ScreenCacheVaultCopy implements VaultLocalCopy {
  /// Creates it.
  const new(this._cache, this._userId);

  final ScreenCache _cache;
  final String? Function() _userId;

  static String _screen(String familyId) => 'family_vault:$familyId';

  @override
  List<VaultRow>? read(String familyId) => _cache
      .read(_screen(familyId), _userId())
      ?.map(
        (r) => (
          id: r['id'] as String,
          ct: r['ct'] as String,
          nonce: r['nonce'] as String,
        ),
      )
      .toList();

  @override
  Future<void> write(String familyId, List<VaultRow> rows) =>
      _cache.write(_screen(familyId), _userId(), <Map<String, dynamic>>[
        for (final r in rows)
          <String, dynamic>{'id': r.id, 'ct': r.ct, 'nonce': r.nonce},
      ]);

  @override
  Future<void> clear(String familyId) => write(familyId, const <VaultRow>[]);
}

/// The family key and its "recovery code saved" mark, in the keystore.
class VaultKeyStore {
  /// Creates it.
  const new(this._vault);

  final DeviceKeyVault _vault;

  /// The family key held on this phone.
  Future<Uint8List?> read(String familyId) async {
    final v = await _vault.read(_keyName(familyId));
    if (v == null) return null;
    try {
      final key = base64.decode(v);
      return key.length == 32 ? Uint8List.fromList(key) : null;
    } on FormatException {
      return null;
    }
  }

  /// Keeps [key]; [saved] is whether the customer confirmed the code.
  Future<void> write(
    String familyId,
    Uint8List key, {
    required bool saved,
  }) async {
    await _vault.write(_keyName(familyId), base64.encode(key));
    await _vault.write(_okName(familyId), saved ? '1' : '0');
    final ids = await _ids()
      ..add(familyId);
    await _vault.write(_index, ids.join(','));
  }

  /// The customer wrote the code down.
  Future<void> markSaved(String familyId) =>
      _vault.write(_okName(familyId), '1');

  /// Whether a key is held here whose recovery code was never confirmed.
  Future<bool> hasUnconfirmed() async {
    for (final id in await _ids()) {
      if (await _vault.read(_keyName(id)) != null &&
          await _vault.read(_okName(id)) != '1') {
        return true;
      }
    }
    return false;
  }

  Future<Set<String>> _ids() async => ((await _vault.read(_index)) ?? '')
      .split(',')
      .where((s) => s.isNotEmpty)
      .toSet();

  /// Removes one family's key.
  Future<void> remove(String familyId) async {
    await _vault.delete(_keyName(familyId));
    await _vault.delete(_okName(familyId));
  }

  /// Removes every key this phone holds, and returns whose they were.
  Future<Set<String>> wipe() async {
    final ids = await _ids();
    for (final id in ids) {
      await _vault.delete(_keyName(id));
      await _vault.delete(_okName(id));
    }
    await _vault.delete(_index);
    return ids;
  }
}

/// The keystore side.
final vaultKeyStoreProvider = Provider<VaultKeyStore>(
  (ref) => const VaultKeyStore(SecureDeviceKeyVault()),
);
