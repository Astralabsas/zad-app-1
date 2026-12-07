/// What `zad_what_i_learned` returns: what Zad is still waiting for the user
/// to confirm, and the log of what it learned. The server scopes both to the
/// signed-in account; this only reads the answer.
library;

/// One thing Zad learned and is waiting to have confirmed.
typedef LearnedPending = ({String id, String summary});

/// One entry in the learned log.
typedef LearnedEntry = ({String summary, DateTime? at});

/// The whole answer.
typedef LearnedLog = ({List<LearnedPending> pending, List<LearnedEntry> log});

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
  );
}
