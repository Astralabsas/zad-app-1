/// The only layer that sees both sides: clear entries above it, ciphertext
/// below it. The key and the PIN stay in the phone's keystore.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/features/private_space/data/private_cipher.dart';
import 'package:zad/features/private_space/data/private_rows_remote.dart';
import 'package:zad/features/private_space/domain/private_entry.dart';
import 'package:zad/shared/bank/data/device_send_key.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';

/// The private space of one account on this phone.
class PrivateSpaceRepository {
  /// Creates it.
  new({
    required PrivateRowsRemote remote,
    required DeviceKeyVault vault,
    required String userId,
    required DateTime Function() now,
  }) : _remote = remote,
       _vault = vault,
       _userId = userId,
       _now = now;

  final PrivateRowsRemote _remote;
  final DeviceKeyVault _vault;
  final String _userId;
  final DateTime Function() _now;

  String get _keyName => 'private_space_key_$_userId';
  String get _pinName => 'private_space_pin_$_userId';
  String get _failsName => 'private_space_fails_$_userId';
  String get _supplyName => 'private_space_supply_$_userId';

  /// A new id for an entry.
  String newId() => const Uuid().v4();

  /// The ciphertext rows on the server.
  Future<List<PrivateRow>> rows() => _remote.fetch();

  // A keystore restored from a backup cannot be unwrapped and throws; that
  // phone has no key, and the recovery key brings it back.
  Future<String?> _read(String name) async {
    try {
      return await _vault.read(name);
    } on Object {
      return null;
    }
  }

  /// This phone's key, when it has one and a PIN to go with it.
  Future<Uint8List?> storedKey() async {
    final key = await _read(_keyName);
    if (key == null || await _read(_pinName) == null) return null;
    return base64.decode(key);
  }

  /// The entries [key] opens, or null when it opens none of [rows]: the wrong
  /// key.
  Future<List<PrivateEntry>?> open(Uint8List key, List<PrivateRow> rows) async {
    final out = <PrivateEntry>[];
    var opened = 0;
    for (final row in rows) {
      final json = await openRow(
        row.blob,
        key: key,
        userId: _userId,
        rowId: row.id,
      );
      if (json == null) continue;
      opened++;
      final entry = PrivateEntry.fromJson(row.id, json);
      if (entry.kind != PrivateKind.check) out.add(entry);
    }
    return opened == 0 ? null : out;
  }

  /// Seals [entry] under [key] and stores it.
  Future<void> save(Uint8List key, PrivateEntry entry) async {
    await _remote.put((
      id: entry.id,
      blob: await sealRow(
        entry.toJson(),
        key: key,
        userId: _userId,
        rowId: entry.id,
      ),
    ));
  }

  /// Removes one entry.
  Future<void> delete(String id) => _remote.delete(id);

  /// A first activation: the marker row goes up first, so a phone never holds
  /// a key the account does not know it has.
  Future<void> activate(Uint8List key, String pin) async {
    await save(key, PrivateEntry(id: newId(), kind: PrivateKind.check));
    await adopt(key, pin);
  }

  /// Keeps [key] on this phone behind [pin].
  Future<void> adopt(Uint8List key, String pin) async {
    await _vault.write(_keyName, base64.encode(key));
    await _vault.write(_pinName, _pinHash(pin));
    await _vault.delete(_failsName);
  }

  /// Deletes every row and everything this phone kept.
  Future<void> wipe() async {
    await _remote.deleteAll();
    for (final name in <String>[_keyName, _pinName, _failsName, _supplyName]) {
      await _vault.delete(name);
    }
  }

  // The PIN locks the screen on this phone; the keystore guards the key.
  String _pinHash(String pin) =>
      sha256.convert(utf8.encode('$_userId|$pin')).toString();

  /// How long before the next guess.
  Future<Duration> pinWait() async {
    final parts = (await _read(_failsName))?.split('|');
    if (parts == null || parts.length != 2) return Duration.zero;
    final at = DateTime.fromMillisecondsSinceEpoch(int.parse(parts[1]));
    final left =
        KidsModeController.backoffFor(int.parse(parts[0])) -
        _now().difference(at);
    return left.isNegative ? Duration.zero : left;
  }

  /// Checks [pin]; a miss starts the same growing delay as the kids PIN.
  Future<bool> checkPin(String pin) async {
    if (await pinWait() > Duration.zero) return false;
    if (await _read(_pinName) == _pinHash(pin)) {
      await _vault.delete(_failsName);
      return true;
    }
    final before = (await _read(_failsName))?.split('|').first;
    final fails = (int.tryParse(before ?? '') ?? 0) + 1;
    await _vault.write(_failsName, '$fails|${_now().millisecondsSinceEpoch}');
    return false;
  }

  /// Whether the supplies reminder is on.
  Future<bool> supplyReminder() async => await _read(_supplyName) == '1';

  /// Turns the supplies reminder on or off.
  Future<void> setSupplyReminder({required bool on}) =>
      _vault.write(_supplyName, on ? '1' : '0');
}

/// Where the key is kept: the Android keystore.
final privateVaultProvider = Provider<DeviceKeyVault>(
  (ref) => const SecureDeviceKeyVault(),
);

/// The signed-in account's private space.
final privateSpaceRepositoryProvider = Provider<PrivateSpaceRepository>(
  (ref) => PrivateSpaceRepository(
    remote: ref.watch(privateRowsRemoteProvider),
    vault: ref.watch(privateVaultProvider),
    userId: ref.watch(signedInUserIdProvider)() ?? '',
    now: ref.watch(nowProvider),
  ),
);
