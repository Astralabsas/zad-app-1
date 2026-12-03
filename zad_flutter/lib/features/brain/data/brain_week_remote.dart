/// The server side of "اتعلّمت الأسبوع ده" and the undoable decisions.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/features/brain/domain/brain_week.dart';

/// Reads `zad_view_brain_week` (E27d). Nothing is written here; taking an item
/// back goes through `zad_agent_undo`.
abstract interface class BrainWeekRemote {
  /// The last [days] days.
  Future<BrainWeek> fetch({int days = 7});
}

/// The real RPC.
class SupabaseBrainWeekRemote implements BrainWeekRemote {
  /// Creates a remote over a Supabase client.
  const new(this._client);

  final SupabaseClient _client;

  @override
  Future<BrainWeek> fetch({int days = 7}) async {
    final result = await _client.rpc<dynamic>(
      'zad_view_brain_week',
      params: <String, dynamic>{'p_days': days},
    );
    if (result is! Map) {
      throw StateError('zad_view_brain_week answered $result');
    }
    return BrainWeek.fromJson(Map<String, dynamic>.from(result));
  }
}

/// The remote, replaceable in tests.
final brainWeekRemoteProvider = Provider<BrainWeekRemote>(
  (ref) => SupabaseBrainWeekRemote(ref.watch(supabaseClientProvider)),
);

/// The week, read each time the brain page opens. No automatic retry:
/// Riverpod's ten of them kept the card spinning for the better part of a
/// minute before its own «could not read» and retry button showed.
final FutureProvider<BrainWeek> brainWeekProvider =
    FutureProvider.autoDispose<BrainWeek>(
      (ref) => ref
          .watch(brainWeekRemoteProvider)
          .fetch()
          .timeout(kScreenReadTimeout),
      retry: (_, _) => null,
    );
