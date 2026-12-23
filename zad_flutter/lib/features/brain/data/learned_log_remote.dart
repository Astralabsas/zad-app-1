/// The one read behind «اللي زاد اتعلّمه»: `zad_what_i_learned`. The server
/// scopes it to the signed-in account. The answer to a waiting one goes through
/// the one door.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import 'package:zad/core/data/commit_my_intent.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/features/brain/domain/learned_log.dart';

/// The read.
abstract interface class LearnedLogRemote {
  /// `zad_what_i_learned`; throws when the server refuses.
  Future<LearnedLog> load();

  /// Records the pending one, or drops it; throws when the server refuses.
  Future<void> answer(String pendingId, {required bool right});
}

/// Over Supabase.
class SupabaseLearnedLogRemote implements LearnedLogRemote {
  /// Creates the remote.
  const new(this._client);

  final SupabaseClient _client;

  @override
  Future<LearnedLog> load() async {
    final parsed = learnedLogFromJson(
      await _client.rpc<dynamic>(
        'zad_what_i_learned',
        params: <String, dynamic>{'p_limit': 50},
      ),
    );
    if (parsed == null) throw StateError('what_i_learned refused');
    return parsed;
  }

  @override
  Future<void> answer(String pendingId, {required bool right}) =>
      commitMyIntent(
        _client,
        kind: right ? 'learned.confirm' : 'learned.reject',
        clientEventId: const Uuid().v4(),
        payload: <String, dynamic>{'pending_id': pendingId},
      );
}

/// The remote, replaceable in tests.
final Provider<LearnedLogRemote> learnedLogRemoteProvider =
    Provider<LearnedLogRemote>(
      (ref) => SupabaseLearnedLogRemote(ref.watch(supabaseClientProvider)),
    );
