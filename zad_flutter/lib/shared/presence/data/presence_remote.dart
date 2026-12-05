/// The server side of «who is home»: the `zad_presence_*` functions.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/shared/presence/domain/presence.dart';

/// What the app asks the server.
abstract interface class PresenceRemote {
  /// `zad_presence_view`.
  Future<PresenceView> view();

  /// Turns sharing with the family on or off.
  Future<void> share({required bool on});

  /// This account's state.
  Future<void> set(Whereabouts state, String source);

  /// The family head saves the home access point's salted hash.
  Future<void> saveWifi({required String salt, required String hash});
}

/// Over Supabase.
class SupabasePresenceRemote implements PresenceRemote {
  /// Creates it.
  const new(this._client);

  final SupabaseClient _client;

  Future<void> _call(String fn, Map<String, dynamic> params) async {
    final answer = await _client.rpc<Object?>(fn, params: params);
    if (answer is Map && answer['ok'] != true) {
      throw StateError('$fn: ${answer['reason']}');
    }
  }

  @override
  Future<PresenceView> view() async =>
      presenceFromJson(await _client.rpc<Object?>('zad_presence_view'));

  @override
  Future<void> share({required bool on}) =>
      _call('zad_presence_share', <String, dynamic>{'p_on': on});

  @override
  Future<void> set(Whereabouts state, String source) => _call(
    'zad_presence_set',
    <String, dynamic>{'p_state': state.name, 'p_source': source},
  );

  @override
  Future<void> saveWifi({required String salt, required String hash}) => _call(
    'zad_presence_wifi_set',
    <String, dynamic>{'p_salt': salt, 'p_hash': hash},
  );
}

/// The remote.
final presenceRemoteProvider = Provider<PresenceRemote>(
  (ref) => SupabasePresenceRemote(ref.watch(supabaseClientProvider)),
);
