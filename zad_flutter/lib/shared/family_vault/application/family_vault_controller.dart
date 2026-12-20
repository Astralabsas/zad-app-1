/// The family vault's state (plan row 8.9). Clear items live here only while
/// the vault is open, and the provider is dropped with the screen.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import 'package:zad/core/data/local/screen_cache.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family_vault/data/vault_crypto.dart';
import 'package:zad/shared/family_vault/data/vault_local.dart';
import 'package:zad/shared/family_vault/data/vault_remote.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';

/// Most a picture may weigh before sealing.
const int kVaultImageMaxBytes = 400 * 1024;

/// Where the user stands.
enum VaultStage {
  /// Reading.
  loading,

  /// Not for this account (a child, kids mode, the switch off, no family).
  closed,

  /// Neither the server nor this phone could be read.
  failed,

  /// The family has no vault yet.
  setup,

  /// The recovery code is on screen, to be written down once.
  showCode,

  /// A vault exists but this phone has no key: the code opens it.
  join,

  /// Open.
  open,
}

/// How joining with a code went.
enum JoinResult {
  /// Done; the vault is open.
  ok,

  /// Not the family's code (or mistyped).
  wrongCode,

  /// The server or the keystore failed.
  failed,
}

/// One thing in the vault.
class VaultItem {
  /// Creates it.
  const new({
    required this.id,
    required this.title,
    required this.body,
    this.emergency = false,
    this.image,
  });

  /// The row id; also bound into the ciphertext.
  final String id;

  /// A short name.
  final String title;

  /// The text.
  final String body;

  /// Whether it is the emergency card (as opposed to a document).
  final bool emergency;

  /// A small picture, or null.
  final Uint8List? image;

  /// The sealed form.
  Map<String, dynamic> toJson() => <String, dynamic>{
    't': title,
    'b': body,
    'e': emergency,
    'i': ?(image == null ? null : base64.encode(image!)),
  };

  /// Reads what [toJson] wrote.
  static VaultItem? fromJson(String id, Map<String, dynamic> j) {
    final t = j['t'];
    final b = j['b'];
    if (t is! String || b is! String) return null;
    final i = j['i'];
    return VaultItem(
      id: id,
      title: t,
      body: b,
      emergency: j['e'] == true,
      image: i is String ? base64.decode(i) : null,
    );
  }
}

/// What the screen draws.
class VaultState {
  /// Creates it.
  const new(
    this.stage, {
    this.items = const <VaultItem>[],
    this.code,
    this.offline = false,
  });

  /// Where the user stands.
  final VaultStage stage;

  /// Decrypted items; empty unless open.
  final List<VaultItem> items;

  /// The recovery code, only while [VaultStage.showCode].
  final String? code;

  /// The items are the copy on this phone: the server was not reached.
  final bool offline;
}

/// Opens and changes the vault.
class FamilyVaultController extends Notifier<VaultState> {
  Uint8List? _key;
  String? _familyId;

  VaultRemote get _remote => ref.read(vaultRemoteProvider);
  VaultKeyStore get _keys => ref.read(vaultKeyStoreProvider);
  VaultLocalCopy get _copy => ref.read(vaultLocalCopyProvider);

  /// Argon2id cost for new wraps; tests lower it.
  VaultKdf kdf = VaultKdf.standard;

  @override
  VaultState build() {
    _key = null;
    unawaited(Future<void>.microtask(() => ref.mounted ? load() : null));
    return const VaultState(VaultStage.loading);
  }

  void _to(VaultStage stage, {String? code}) {
    if (ref.mounted) state = VaultState(stage, code: code);
  }

  /// Works out whether this is a first time, a new phone, or an open vault.
  Future<void> load() async {
    _key = null;
    _to(VaultStage.loading);
    final fam = ref.read(familyControllerProvider).family?.id;
    if (!ref.read(privateSpaceAllowedProvider) || fam == null) {
      return _to(VaultStage.closed);
    }
    _familyId = fam;
    // The copy on the phone first: it must open with no network.
    final held = await _keys.read(fam);
    final saved = _copy.read(fam);
    if (held != null && saved != null) {
      final items = await _decryptAll(held, saved, fam);
      if (items != null) {
        _key = held;
        if (ref.mounted) {
          state = VaultState(VaultStage.open, items: items, offline: true);
        }
        unawaited(_refresh(held, fam));
        return;
      }
    }
    try {
      if (!await _remote.enabled()) return _to(VaultStage.closed);
      final wrapped = await _remote.fetchKey(fam);
      if (wrapped == null) return _to(VaultStage.setup);
      if (held != null) {
        final rows = await _remote.fetchItems(fam);
        final items = await _decryptAll(held, rows, fam);
        if (items != null) {
          await _copy.write(fam, rows);
          _key = held;
          if (ref.mounted) state = VaultState(VaultStage.open, items: items);
          return;
        }
      }
      _to(VaultStage.join);
    } on Object {
      _to(VaultStage.failed);
    }
  }

  // Quietly brings the phone's copy up to date; offline stays as it was.
  Future<void> _refresh(Uint8List key, String fam) async {
    try {
      final rows = await _remote.fetchItems(fam);
      final items = await _decryptAll(key, rows, fam);
      if (items == null || !ref.mounted || _key == null) return;
      await _copy.write(fam, rows);
      if (ref.mounted && _key != null) {
        state = VaultState(VaultStage.open, items: items);
      }
    } on Object {
      // No network: the copy on the phone stands.
    }
  }

  // Null when any row does not open with [key]: a swapped, damaged or foreign
  // row is never shown quietly.
  Future<List<VaultItem>?> _decryptAll(
    Uint8List key,
    List<VaultRow> rows,
    String fam,
  ) async {
    final out = <VaultItem>[];
    for (final r in rows) {
      final j = await openItem(
        (ct: r.ct, nonce: r.nonce),
        key: key,
        familyId: fam,
        itemId: r.id,
      );
      final item = j == null ? null : VaultItem.fromJson(r.id, j);
      if (item == null) return null;
      out.add(item);
    }
    return out;
  }

  /// First activation: makes the key and the code, which then shows once.
  Future<bool> create() async {
    final fam = _familyId;
    if (fam == null) return false;
    try {
      final key = newVaultKey();
      final code = newRecoveryCode();
      final wrapped = await wrapKey(
        key,
        code: cleanRecoveryCode(code)!,
        familyId: fam,
        kdf: kdf,
      );
      // The phone first: a key on the server that no phone holds, under a code
      // nobody saw, would lock the family out for good.
      await _keys.write(fam, key, saved: false);
      if (!await _putKey(fam, wrapped)) {
        // Another adult's vault, or none: this key opens neither.
        await _keys.remove(fam);
        return false;
      }
      await _copy.write(fam, const <VaultRow>[]);
      _key = key;
      _to(VaultStage.showCode, code: code);
      return true;
    } on Object {
      return false;
    }
  }

  // Whether the server now holds [wrapped]. A request that failed on the way
  // back may still have been stored, so a failure is settled by reading; it
  // throws when that cannot be read either.
  Future<bool> _putKey(
    String fam,
    WrappedKey wrapped, {
    bool replace = false,
  }) async {
    try {
      await _remote.putKey(fam, wrapped, replace: replace);
      return true;
    } on Object {
      return (await _remote.fetchKey(fam))?.ct == wrapped.ct;
    }
  }

  /// The customer wrote the code down.
  Future<void> confirmCode() async {
    final fam = _familyId;
    if (fam == null || _key == null) return;
    await _keys.markSaved(fam);
    if (ref.mounted) state = const VaultState(VaultStage.open);
  }

  /// A new code for the same key (the old one stops working). Shown once.
  Future<bool> newCode() async {
    final fam = _familyId;
    final key = _key;
    if (fam == null || key == null) return false;
    try {
      final code = newRecoveryCode();
      final wrapped = await wrapKey(
        key,
        code: cleanRecoveryCode(code)!,
        familyId: fam,
        kdf: kdf,
      );
      if (!await _putKey(fam, wrapped, replace: true)) return false;
      await _keys.write(fam, key, saved: false);
      _to(VaultStage.showCode, code: code);
      return true;
    } on Object {
      return false;
    }
  }

  /// A second adult's phone, or a new phone, with the recovery code.
  Future<JoinResult> join(String typed) async {
    final fam = _familyId;
    if (fam == null) return JoinResult.failed;
    try {
      final wrapped = await _remote.fetchKey(fam);
      if (wrapped == null) return JoinResult.failed;
      final key = await unwrapKey(wrapped, typed: typed, familyId: fam);
      if (key == null) return JoinResult.wrongCode;
      final rows = await _remote.fetchItems(fam);
      final items = await _decryptAll(key, rows, fam);
      if (items == null) return JoinResult.failed;
      // Typing the code proves they hold it.
      await _keys.write(fam, key, saved: true);
      await _copy.write(fam, rows);
      _key = key;
      if (ref.mounted) state = VaultState(VaultStage.open, items: items);
      return JoinResult.ok;
    } on Object {
      return JoinResult.failed;
    }
  }

  /// A new row id.
  String newId() => const Uuid().v4();

  /// Adds or changes an item. Nothing is queued: offline, it says no.
  Future<bool> save(VaultItem item) async {
    final fam = _familyId;
    final key = _key;
    if (fam == null || key == null) return false;
    if ((item.image?.length ?? 0) > kVaultImageMaxBytes) return false;
    try {
      final box = await sealItem(
        item.toJson(),
        key: key,
        familyId: fam,
        itemId: item.id,
      );
      final row = (id: item.id, ct: box.ct, nonce: box.nonce);
      await _remote.putItem(fam, row);
      final items = <VaultItem>[
        for (final e in state.items)
          if (e.id != item.id) e,
        item,
      ];
      if (ref.mounted && _key != null) {
        state = VaultState(VaultStage.open, items: items);
        await _copy.write(fam, <VaultRow>[
          ...?_copy.read(fam)?.where((r) => r.id != item.id),
          row,
        ]);
      }
      return true;
    } on Object {
      return false;
    }
  }

  /// Removes an item.
  Future<bool> remove(String id) async {
    final fam = _familyId;
    if (fam == null || _key == null) return false;
    try {
      await _remote.deleteItem(id);
      if (ref.mounted && _key != null) {
        state = VaultState(
          VaultStage.open,
          items: <VaultItem>[
            for (final e in state.items)
              if (e.id != id) e,
          ],
        );
        await _copy.write(fam, <VaultRow>[
          ...?_copy.read(fam)?.where((r) => r.id != id),
        ]);
      }
      return true;
    } on Object {
      return false;
    }
  }
}

/// The vault. Dropped, with everything decrypted, when the screen closes.
// The family of autoDispose providers has no public name to annotate with.
// ignore: specify_nonobvious_property_types
final familyVaultControllerProvider =
    NotifierProvider.autoDispose<FamilyVaultController, VaultState>(
      FamilyVaultController.new,
    );

/// The copy of the items on this phone, for the signed-in account.
final vaultLocalCopyProvider = Provider<VaultLocalCopy>((ref) {
  // Asked on every use: this provider outlives a change of account.
  String? uid() {
    try {
      return ref.read(supabaseClientProvider).auth.currentUser?.id;
    } on Object {
      return null;
    }
  }

  return ScreenCacheVaultCopy(ref.watch(screenCacheProvider), uid);
});

/// Whether this phone holds a vault key whose recovery code was never
/// confirmed: signing out would wipe it, so the sign-out dialog says so.
// ignore: specify_nonobvious_property_types
final vaultUnconfirmedProvider = FutureProvider.autoDispose<bool>(
  (ref) => ref.watch(vaultKeyStoreProvider).hasUnconfirmed(),
);

/// Wipes the key and the local copy: sign-out (see `account_scope_wiring`).
Future<void> wipeFamilyVault(Ref ref) async {
  final ids = await ref.read(vaultKeyStoreProvider).wipe();
  final copy = ref.read(vaultLocalCopyProvider);
  for (final id in ids) {
    await copy.clear(id);
  }
}

/// Whether the vault exists for whoever holds the phone: never for a child
/// account or in kids mode, and only while the server switch is on.
// ignore: specify_nonobvious_property_types
final familyVaultAvailableProvider = FutureProvider.autoDispose<bool>((
  ref,
) async {
  if (!ref.watch(privateSpaceAllowedProvider)) return false;
  try {
    return await ref.watch(vaultRemoteProvider).enabled();
  } on Object {
    return false;
  }
});
