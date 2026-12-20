/// The family vault's cryptography (plan row 8.9). Nothing home-made: a random
/// 256-bit family key seals each item with XChaCha20-Poly1305 and a fresh
/// random nonce, the item id (and the family id) bound as associated data. The
/// key is wrapped for the server with a key Argon2id derives from a generated
/// recovery code; the server never holds the code or the key.
library;

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

/// Family key length in bytes.
const int kVaultKeyBytes = 32;

/// Recovery code length: 28 Crockford base32 characters = 140 bits.
const int kRecoveryChars = 28;

// Crockford base32: no I, L, O or U.
const String _alphabet = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';

final Cipher _cipher = Xchacha20.poly1305Aead();

/// What the server stores of one sealed thing: ciphertext (with its tag) and
/// the nonce, both base64.
typedef VaultBox = ({String ct, String nonce});

/// Argon2id cost. Stored beside the wrapped key so it can be raised later.
class VaultKdf {
  /// Creates the parameters.
  const new({
    required this.memoryKb,
    required this.iterations,
    required this.parallelism,
  });

  /// OWASP's floor for Argon2id: 19 MiB, 2 passes, 1 lane.
  static const VaultKdf standard = VaultKdf(
    memoryKb: 19456,
    iterations: 2,
    parallelism: 1,
  );

  /// 1 KiB blocks.
  final int memoryKb;

  /// Passes.
  final int iterations;

  /// Lanes.
  final int parallelism;

  /// Whether a server-supplied cost is sane: not so cheap that the wrap is
  /// weak, not so dear that a hostile row freezes the phone.
  bool get acceptable =>
      memoryKb >= 8 * parallelism &&
      memoryKb <= 262144 &&
      iterations >= 1 &&
      iterations <= 10 &&
      parallelism >= 1 &&
      parallelism <= 8;
}

/// A new random family key.
Uint8List newVaultKey([Random? random]) {
  final r = random ?? Random.secure();
  return Uint8List.fromList(
    List<int>.generate(kVaultKeyBytes, (_) => r.nextInt(256)),
  );
}

/// A new recovery code: seven groups of four characters.
String newRecoveryCode([Random? random]) {
  final r = random ?? Random.secure();
  final chars = List<String>.generate(
    kRecoveryChars,
    (_) => _alphabet[r.nextInt(32)],
  );
  return <String>[
    for (var i = 0; i < chars.length; i += 4) chars.sublist(i, i + 4).join(),
  ].join('-');
}

/// [typed] cleaned the way people mistype it, or null when it cannot be a code.
String? cleanRecoveryCode(String typed) {
  final text = typed
      .toUpperCase()
      .replaceAll(RegExp('[^0-9A-Z]'), '')
      .replaceAll('O', '0')
      .replaceAll('I', '1')
      .replaceAll('L', '1');
  if (text.length != kRecoveryChars) return null;
  return text.split('').every(_alphabet.contains) ? text : null;
}

List<int> _itemAad(String familyId, String itemId) =>
    utf8.encode('zad-vault-item-v1|$familyId|$itemId');

List<int> _wrapAad(String familyId) =>
    utf8.encode('zad-vault-wrap-v1|$familyId');

Future<VaultBox> _seal(List<int> clear, List<int> key, List<int> aad) async {
  final box = await _cipher.encrypt(clear, secretKey: SecretKey(key), aad: aad);
  return (
    ct: base64.encode(<int>[...box.cipherText, ...box.mac.bytes]),
    nonce: base64.encode(box.nonce),
  );
}

Future<Uint8List?> _open(VaultBox box, List<int> key, List<int> aad) async {
  try {
    final ct = base64.decode(box.ct);
    if (ct.length < 16) return null;
    final clear = await _cipher.decrypt(
      SecretBox(
        ct.sublist(0, ct.length - 16),
        nonce: base64.decode(box.nonce),
        mac: Mac(ct.sublist(ct.length - 16)),
      ),
      secretKey: SecretKey(key),
      aad: aad,
    );
    return Uint8List.fromList(clear);
  } on SecretBoxAuthenticationError {
    return null;
  } on FormatException {
    return null;
  }
}

/// [json] sealed for item [itemId] of [familyId].
Future<VaultBox> sealItem(
  Map<String, dynamic> json, {
  required Uint8List key,
  required String familyId,
  required String itemId,
}) => _seal(utf8.encode(jsonEncode(json)), key, _itemAad(familyId, itemId));

/// What [sealItem] sealed, or null for another key, another item id, or damage.
Future<Map<String, dynamic>?> openItem(
  VaultBox box, {
  required Uint8List key,
  required String familyId,
  required String itemId,
}) async {
  final clear = await _open(box, key, _itemAad(familyId, itemId));
  if (clear == null) return null;
  try {
    final j = jsonDecode(utf8.decode(clear));
    return j is Map<String, dynamic> ? j : null;
  } on FormatException {
    return null;
  }
}

/// The key the recovery code derives, for the given salt and cost.
Future<List<int>> _derive(String code, List<int> salt, VaultKdf kdf) async {
  final derived = await Argon2id(
    parallelism: kdf.parallelism,
    memory: kdf.memoryKb,
    iterations: kdf.iterations,
    hashLength: 32,
  ).deriveKey(secretKey: SecretKey(utf8.encode(code)), nonce: salt);
  final bytes = await derived.extractBytes();
  return bytes;
}

/// The family key wrapped under a recovery code: what the server may keep.
typedef WrappedKey = ({String ct, String nonce, String salt, VaultKdf kdf});

/// Wraps [key] under the recovery [code] (already cleaned).
Future<WrappedKey> wrapKey(
  Uint8List key, {
  required String code,
  required String familyId,
  VaultKdf kdf = VaultKdf.standard,
  Random? random,
}) async {
  final r = random ?? Random.secure();
  final salt = List<int>.generate(16, (_) => r.nextInt(256));
  final box = await _seal(
    key,
    await _derive(code, salt, kdf),
    _wrapAad(familyId),
  );
  return (ct: box.ct, nonce: box.nonce, salt: base64.encode(salt), kdf: kdf);
}

/// The family key, or null when [typed] is not the code that wrapped it.
Future<Uint8List?> unwrapKey(
  WrappedKey wrapped, {
  required String typed,
  required String familyId,
}) async {
  final code = cleanRecoveryCode(typed);
  if (code == null || !wrapped.kdf.acceptable) return null;
  try {
    final derived = await _derive(
      code,
      base64.decode(wrapped.salt),
      wrapped.kdf,
    );
    final key = await _open(
      (ct: wrapped.ct, nonce: wrapped.nonce),
      derived,
      _wrapAad(familyId),
    );
    return key?.length == kVaultKeyBytes ? key : null;
  } on FormatException {
    return null;
  }
}
