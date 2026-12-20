/// Home Assistant's REST API (developers.home-assistant.io/docs/api/rest).
///
/// The address and token live here and nowhere else: this client is the only
/// thing that sees them, and it talks to the user's own Home Assistant only,
/// never to Zad's servers. Nothing here logs a URL, a header or a body.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:zad/features/smart_home/domain/ha_device.dart';
import 'package:zad/shared/bank/data/device_send_key.dart';

/// Home Assistant refused the token (401 or 403).
class HaUnauthorized implements Exception {
  /// Creates it.
  const new();
}

/// Home Assistant did not answer: off the home network, wrong address, down.
class HaUnreachable implements Exception {
  /// Creates it.
  const new();
}

/// A connection to one Home Assistant.
class HaClient {
  /// Creates a client for the address `_base` with `_token`.
  new(this._http, this._base, this._token);

  final http.Client _http;
  final Uri _base;
  final String _token;

  Future<http.Response> _send(
    String method,
    String path, [
    Map<String, Object?>? body,
  ]) async {
    // A redirect is never followed: it could carry the token to another host.
    final req = http.Request(method, _base.replace(path: path))
      ..followRedirects = false
      ..headers['Authorization'] = 'Bearer $_token'
      ..headers['Content-Type'] = 'application/json';
    if (body != null) req.body = jsonEncode(body);
    try {
      final res = await http.Response.fromStream(
        await _http.send(req).timeout(const Duration(seconds: 8)),
      );
      if (res.statusCode == 401 || res.statusCode == 403) {
        throw const HaUnauthorized();
      }
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw const HaUnreachable();
      }
      return res;
    } on TimeoutException {
      throw const HaUnreachable();
    } on SocketException {
      throw const HaUnreachable();
    } on HandshakeException {
      throw const HaUnreachable();
    } on http.ClientException {
      throw const HaUnreachable();
    }
  }

  /// `GET /api/`: the address answers and the token is accepted.
  Future<void> ping() => _send('GET', '/api/');

  /// `GET /api/states`, kept to the six listed domains and sorted by name.
  Future<List<HaDevice>> devices() async {
    final res = await _send('GET', '/api/states');
    final Object? json;
    try {
      json = jsonDecode(utf8.decode(res.bodyBytes));
    } on FormatException {
      throw const HaUnreachable(); // an address that is not Home Assistant
    }
    if (json is! List) throw const HaUnreachable();
    return <HaDevice>[for (final e in json) ?HaDevice.fromJson(e)]
      ..sort((a, b) => a.name.compareTo(b.name));
  }

  /// `POST /api/services/<domain>/<service>`. The reply only lists what
  /// changed meanwhile; whether it worked is read back from the states.
  Future<void> call(String domain, String service, Map<String, Object?> data) =>
      _send('POST', '/api/services/$domain/$service', data);
}

/// The address and token, kept in the Android keystore only.
class HaCredentialStore {
  /// Creates the store over the keystore.
  const new(this._vault);

  final DeviceKeyVault _vault;

  static const String _addressKey = 'smart_home_address';
  static const String _tokenKey = 'smart_home_token';

  /// The saved connection, or null when none (or the keystore cannot be read).
  Future<({Uri base, String token})?> read() async {
    try {
      final a = await _vault.read(_addressKey);
      final t = await _vault.read(_tokenKey);
      if (a == null || t == null) return null;
      final base = Uri.tryParse(a);
      return base == null ? null : (base: base, token: t);
    } on Object {
      return null;
    }
  }

  /// Saves a connection that has just been tested.
  Future<void> save(Uri base, String token) async {
    await _vault.write(_addressKey, base.toString());
    await _vault.write(_tokenKey, token);
  }

  /// Removes both. Never throws: it runs in the sign-out path.
  Future<void> clear() async {
    for (final k in <String>[_addressKey, _tokenKey]) {
      try {
        await _vault.delete(k);
      } on Object {
        // No keystore (a test host); nothing to wipe.
      }
    }
  }
}
