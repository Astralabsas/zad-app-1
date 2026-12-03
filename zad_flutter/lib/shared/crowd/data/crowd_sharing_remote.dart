/// The crowd-sharing switch: whether the prices the customer reports, and
/// their shopping-list items, feed the shared numbers (E32).
///
/// Two server calls, both existing RPCs (migration `20261202200000`):
/// `zad_crowd_sharing()` reads the switch and `zad_set_crowd_sharing(p_on)`
/// writes it and answers with the value it stored. Online and direct: there
/// is no outbox, because a switch that is queued and sent later would say
/// one thing on the phone and another on the server.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/core/data/providers.dart';

/// Reads and writes the switch over RPC.
class CrowdSharingRemote {
  /// Creates a remote over a Supabase client.
  const new(this._client);

  final SupabaseClient _client;

  /// The server's value: true when sharing is on. Throws when the server
  /// cannot be reached or answers something that is not a boolean.
  Future<bool> read() async {
    final v = await _client.rpc<dynamic>('zad_crowd_sharing');
    if (v is! bool) throw StateError('zad_crowd_sharing answered $v');
    return v;
  }

  /// Stores [on] and returns the value the server kept. Throws on failure,
  /// so the caller never shows a change that did not happen.
  Future<bool> write({required bool on}) async {
    final v = await _client.rpc<dynamic>(
      'zad_set_crowd_sharing',
      params: <String, dynamic>{'p_on': on},
    );
    if (v is! bool) throw StateError('zad_set_crowd_sharing answered $v');
    return v;
  }
}

/// The remote in use; tests override it with a fake.
final crowdSharingRemoteProvider = Provider<CrowdSharingRemote>(
  (ref) => CrowdSharingRemote(ref.watch(supabaseClientProvider)),
);
