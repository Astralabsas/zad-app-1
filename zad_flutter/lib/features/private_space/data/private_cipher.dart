/// The private space's encryption: XChaCha20-Poly1305 from `cryptography`,
/// with a random 256-bit key that never leaves the phone except as the
/// recovery key the user copies. Nothing here is a home-made cipher.
library;

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' show sha256;
import 'package:cryptography/cryptography.dart';

/// Key length in bytes.
const int kPrivateKeyBytes = 32;

const int _version = 1;
const int _nonceBytes = 24;
const int _macBytes = 16;

final Cipher _cipher = Xchacha20.poly1305Aead();

/// A new random key.
Uint8List newPrivateKey([Random? random]) {
  final r = random ?? Random.secure();
  return Uint8List.fromList(
    List<int>.generate(kPrivateKeyBytes, (_) => r.nextInt(256)),
  );
}

// Binds a row to its owner and id, so one row's bytes cannot stand in for
// another's.
List<int> _aad(String userId, String rowId) =>
    utf8.encode('zad-private-v1|$userId|$rowId');

/// [json] sealed as base64(version, nonce, ciphertext, tag).
Future<String> sealRow(
  Map<String, dynamic> json, {
  required Uint8List key,
  required String userId,
  required String rowId,
}) async {
  final box = await _cipher.encrypt(
    utf8.encode(jsonEncode(json)),
    secretKey: SecretKey(key),
    aad: _aad(userId, rowId),
  );
  return base64.encode(<int>[_version, ...box.concatenation()]);
}

/// What [sealRow] sealed, or null for another key, another row, or damage.
Future<Map<String, dynamic>?> openRow(
  String blob, {
  required Uint8List key,
  required String userId,
  required String rowId,
}) async {
  try {
    final bytes = base64.decode(blob);
    if (bytes.length <= 1 + _nonceBytes + _macBytes || bytes[0] != _version) {
      return null;
    }
    final clear = await _cipher.decrypt(
      SecretBox.fromConcatenation(
        bytes.sublist(1),
        nonceLength: _nonceBytes,
        macLength: _macBytes,
      ),
      secretKey: SecretKey(key),
      aad: _aad(userId, rowId),
    );
    return jsonDecode(utf8.decode(clear)) as Map<String, dynamic>;
  } on SecretBoxAuthenticationError {
    return null;
  } on FormatException {
    return null;
  }
}

// ── the recovery key: the key itself, readable and typo-checked ────────

// Crockford base32: no I, L, O or U.
const String _alphabet = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';
const int _checkBytes = 2;
const int _recoveryChars = 55; // 34 bytes in 5-bit steps

List<int> _checksum(List<int> key) =>
    sha256.convert(key).bytes.sublist(0, _checkBytes);

/// The key as eleven groups of five characters.
String recoveryKeyOf(Uint8List key) {
  final bytes = <int>[...key, ..._checksum(key)];
  final out = StringBuffer();
  var buffer = 0;
  var bits = 0;
  for (final b in bytes) {
    buffer = ((buffer << 8) | b) & 0xFFF;
    bits += 8;
    while (bits >= 5) {
      bits -= 5;
      out.write(_alphabet[(buffer >> bits) & 31]);
    }
  }
  if (bits > 0) out.write(_alphabet[(buffer << (5 - bits)) & 31]);
  final text = out.toString();
  return <String>[
    for (var i = 0; i < text.length; i += 5)
      text.substring(i, min(i + 5, text.length)),
  ].join('-');
}

/// The key in what the user typed or pasted, or null when it is mistyped.
/// Spaces, dashes and case do not matter; O reads as 0, I and L as 1.
Uint8List? keyFromRecovery(String typed) {
  final text = typed
      .toUpperCase()
      .replaceAll(RegExp(r'[^0-9A-Z]'), '')
      .replaceAll('O', '0')
      .replaceAll('I', '1')
      .replaceAll('L', '1');
  if (text.length != _recoveryChars) return null;
  final bytes = <int>[];
  var buffer = 0;
  var bits = 0;
  for (var i = 0; i < text.length; i++) {
    final v = _alphabet.indexOf(text[i]);
    if (v < 0) return null;
    buffer = ((buffer << 5) | v) & 0x1FFF;
    bits += 5;
    if (bits >= 8) {
      bits -= 8;
      bytes.add((buffer >> bits) & 0xFF);
    }
  }
  if (bytes.length != kPrivateKeyBytes + _checkBytes) return null;
  final key = Uint8List.fromList(bytes.sublist(0, kPrivateKeyBytes));
  final check = _checksum(key);
  for (var i = 0; i < _checkBytes; i++) {
    if (bytes[kPrivateKeyBytes + i] != check[i]) return null;
  }
  return key;
}
