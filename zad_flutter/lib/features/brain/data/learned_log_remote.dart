/// The one read behind «اللي زاد اتعلّمه»: `zad_what_i_learned`. The server
/// scopes it to the signed-in account; nothing is written.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/features/brain/domain/learned_log.dart';

/// The read.
abstract interface class LearnedLogRemote {
  /// `zad_what_i_learned`; throws when the server refuses.
  Future<LearnedLog> load();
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
}

/// The remote, replaceable in tests.
final Provider<LearnedLogRemote> learnedLogRemoteProvider =
    Provider<LearnedLogRemote>(
      (ref) => SupabaseLearnedLogRemote(ref.watch(supabaseClientProvider)),
    );
