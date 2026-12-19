/// The family council: a small question put to the home with a few options,
/// where each member says «عايزه / عادي / مش مناسب» and the server settles it.
/// Reading is `zad_council_state`; opening, voting, settling and rating go
/// through the council functions, which answer `{ok, reason}` and decide who
/// may. Nothing here shows who voted what: the server never sends it.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/data/sync/sync_failure.dart';

/// A refusal that also carries the numbers `need_votes` comes with.
class CouncilRefusal extends ServerRefusal {
  /// Creates a refusal.
  const new(super.function, super.reason, {this.have, this.need});

  /// Votes counted so far, when the server said.
  final int? have;

  /// Votes needed, when the server said.
  final int? need;
}

/// My answer on one option: `score` is -1, 0 or 1.
typedef CouncilVote = ({int score, bool veto});

/// One council session, from this member's side.
typedef CouncilSession = ({
  String id,
  String topic,
  String domain,
  List<String> options,
  String status,
  DateTime? closesAt,
  bool mine,
  bool canResolve,
  bool canVeto,
  Map<String, CouncilVote> myVotes,
  int voted,
  int members,
  String? decision,
  bool iGaveWay,
  bool canRate,
  String? outcome,
});

/// `zad_council_state`'s answer.
typedef CouncilState = ({
  bool enabled,
  bool inFamily,
  bool canOpenProtected,
  List<CouncilSession> sessions,
});

/// A state that draws nothing.
const CouncilState councilOff = (
  enabled: false,
  inFamily: false,
  canOpenProtected: false,
  sessions: <CouncilSession>[],
);

CouncilSession? _session(Object? raw) {
  try {
    final m = raw! as Map;
    final status = m['status'] as String;
    if (status != 'open' && status != 'resolved' && status != 'cancelled') {
      return null;
    }
    final options = <String>[
      for (final o in m['options'] as List<dynamic>) o as String,
    ];
    final votes = <String, CouncilVote>{};
    final rawVotes = m['my_votes'];
    if (rawVotes is Map) {
      for (final e in rawVotes.entries) {
        final v = e.value;
        if (e.key is String && v is Map) {
          votes[e.key as String] = (
            score: ((v['score'] as num?) ?? 0).round().clamp(-1, 1),
            veto: v['veto'] == true,
          );
        }
      }
    }
    return (
      id: m['id'] as String,
      topic: m['topic'] as String,
      domain: (m['domain'] as String?) ?? 'general',
      options: options,
      status: status,
      closesAt: DateTime.tryParse((m['closes_at'] as String?) ?? ''),
      mine: m['mine'] == true,
      canResolve: m['can_resolve'] == true,
      canVeto: m['can_veto'] == true,
      myVotes: votes,
      voted: ((m['voted'] as num?) ?? 0).toInt(),
      members: ((m['members'] as num?) ?? 0).toInt(),
      decision: m['decision'] as String?,
      iGaveWay: m['i_gave_way'] == true,
      canRate: m['can_rate'] == true,
      outcome: m['outcome'] as String?,
    );
  } on Object {
    return null;
  }
}

/// `zad_council_state`'s answer. A session that does not parse is left out; an
/// answer that is not a map draws nothing.
CouncilState councilFromJson(Object? json) {
  if (json is! Map || json['ok'] == false) return councilOff;
  final rows = json['sessions'];
  return (
    enabled: json['enabled'] == true,
    inFamily: json['in_family'] == true,
    canOpenProtected: json['can_open_protected'] == true,
    sessions: <CouncilSession>[
      if (rows is List)
        for (final raw in rows)
          if (_session(raw) case final CouncilSession s) s,
    ],
  );
}

/// Reads and writes. A refusal throws `ServerRefusal`.
abstract interface class CouncilRemote {
  /// This member's view.
  Future<CouncilState> load();

  /// Opens a session for [hours].
  Future<void> open({
    required String topic,
    required String domain,
    required List<String> options,
    required int hours,
  });

  /// Says [score] (-1, 0, 1) on one [option], with a veto if [veto].
  Future<void> vote(
    String session,
    String option, {
    required int score,
    required bool veto,
  });

  /// Settles the session; returns the chosen option.
  Future<String> resolve(String session);

  /// Says whether the decision worked.
  Future<void> outcome(String session, {required bool worked});
}

/// Over Supabase.
class SupabaseCouncilRemote implements CouncilRemote {
  /// Creates the remote.
  const new(this._client);

  final SupabaseClient _client;

  Future<Map<dynamic, dynamic>> _call(
    String function,
    Map<String, dynamic> params,
  ) async {
    final answer = await _client.rpc<Object?>(function, params: params);
    if (answer is! Map) throw CouncilRefusal(function, 'bad_answer');
    if (answer['ok'] != true) {
      throw CouncilRefusal(
        function,
        (answer['reason'] as String?) ?? 'refused',
        have: (answer['have'] as num?)?.toInt(),
        need: (answer['need'] as num?)?.toInt(),
      );
    }
    return answer;
  }

  @override
  Future<CouncilState> load() async =>
      councilFromJson(await _client.rpc<Object?>('zad_council_state'));

  @override
  Future<void> open({
    required String topic,
    required String domain,
    required List<String> options,
    required int hours,
  }) async {
    await _call('zad_council_open', <String, dynamic>{
      'p_topic': topic,
      'p_domain': domain,
      'p_options': options,
      'p_hours': hours,
    });
  }

  @override
  Future<void> vote(
    String session,
    String option, {
    required int score,
    required bool veto,
  }) async {
    await _call('zad_council_vote', <String, dynamic>{
      'p_session': session,
      'p_option': option,
      'p_score': score,
      'p_veto': veto,
    });
  }

  @override
  Future<String> resolve(String session) async {
    final answer = await _call('zad_council_resolve', <String, dynamic>{
      'p_session': session,
    });
    return (answer['option'] as String?) ?? '';
  }

  @override
  Future<void> outcome(String session, {required bool worked}) async {
    await _call('zad_council_outcome', <String, dynamic>{
      'p_session': session,
      'p_worked': worked,
    });
  }
}

/// The remote.
final councilRemoteProvider = Provider<CouncilRemote>(
  (ref) => SupabaseCouncilRemote(ref.watch(supabaseClientProvider)),
);

/// This member's council; refetched with `ref.invalidate` after any change.
final FutureProvider<CouncilState> familyCouncilProvider =
    FutureProvider.autoDispose<CouncilState>(
      (ref) => ref.watch(councilRemoteProvider).load(),
    );
