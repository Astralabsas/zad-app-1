/// What `zad_what_i_learned` returns: what Zad is still waiting for the user
/// to confirm, and the log of what it learned. The server scopes both to the
/// signed-in account; this only reads the answer.
library;

/// One thing Zad learned and is waiting to have confirmed.
typedef LearnedPending = ({String id, String summary});

/// One entry in the learned log.
typedef LearnedEntry = ({String summary, DateTime? at});

/// A finished day plan. result: done_all, done_part or changed.
/// resultValue: the share done (0-100).
typedef LearnedPlan = ({
  String label,
  String result,
  int resultValue,
  DateTime? at,
});

/// The whole answer. plans is empty when the server does not send it
/// (older servers).
typedef LearnedLog = ({
  List<LearnedPending> pending,
  List<LearnedEntry> log,
  List<LearnedPlan> plans,
});

/// Parses the RPC answer; null for anything that is not `{ok: true}`.
LearnedLog? learnedLogFromJson(Object? json) {
  if (json is! Map || json['ok'] != true) return null;
  List<Map<dynamic, dynamic>> rows(Object? v) =>
      v is List ? v.whereType<Map<dynamic, dynamic>>().toList() : const [];
  return (
    pending: <LearnedPending>[
      for (final r in rows(json['pending']))
        (id: '${r['id'] ?? ''}', summary: '${r['summary'] ?? ''}'.trim()),
    ],
    log: <LearnedEntry>[
      for (final r in rows(json['log']))
        (
          summary: '${r['summary'] ?? ''}'.trim(),
          at: DateTime.tryParse('${r['at'] ?? ''}')?.toLocal(),
        ),
    ],
    plans: <LearnedPlan>[
      for (final r in rows(json['plans']))
        (
          label: '${r['label'] ?? ''}'.trim(),
          result: '${r['result'] ?? ''}',
          resultValue: num.tryParse('${r['result_value'] ?? ''}')?.round() ?? 0,
          at: DateTime.tryParse('${r['result_at'] ?? ''}')?.toLocal(),
        ),
    ],
  );
}
