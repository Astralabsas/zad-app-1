/// The three reads behind the track-record page. All three are scoped by the
/// server to the signed-in account (its own rows, or its country's public
/// links); nothing is written.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/features/brain/domain/track_record.dart';

/// The reads.
abstract interface class TrackRecordRemote {
  /// `zad_memory_accuracy` for this account.
  Future<MemoryAccuracy?> memoryAccuracy();

  /// `zad_my_kind_outcomes`.
  Future<List<KindOutcome>> kindOutcomes();

  /// `zad_week_trends`, trend rows only.
  Future<List<WeekTrend>> weekTrends();
}

/// Over Supabase.
class SupabaseTrackRecordRemote implements TrackRecordRemote {
  /// Creates the remote.
  const new(this._client);

  final SupabaseClient _client;

  @override
  Future<MemoryAccuracy?> memoryAccuracy() async {
    // Null would mean «everyone», which the server refuses a customer.
    final me = _client.auth.currentUser?.id;
    if (me == null) throw StateError('not signed in');
    return memoryAccuracyFromJson(
      await _client.rpc<dynamic>(
        'zad_memory_accuracy',
        params: <String, dynamic>{'p_user': me},
      ),
    );
  }

  @override
  Future<List<KindOutcome>> kindOutcomes() async =>
      kindOutcomesFromJson(await _client.rpc<dynamic>('zad_my_kind_outcomes'));

  @override
  Future<List<WeekTrend>> weekTrends() async =>
      weekTrendsFromJson(await _client.rpc<dynamic>('zad_week_trends'));
}

/// The remote, replaceable in tests.
final Provider<TrackRecordRemote> trackRecordRemoteProvider =
    Provider<TrackRecordRemote>(
      (ref) => SupabaseTrackRecordRemote(ref.watch(supabaseClientProvider)),
    );
