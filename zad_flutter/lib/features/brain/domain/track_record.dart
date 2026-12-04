/// What Zad can show about its own record: how often what it remembers was
/// confirmed (`zad_memory_accuracy`), what happened after each kind of
/// message (`zad_my_kind_outcomes`), and the videos trending in the
/// account's country (`zad_week_trends`). Counted by the server; this only
/// reads the answers.
library;

/// The last 90 days' «is this right?» answers.
typedef MemoryAccuracy = ({
  int asked,
  int answered,
  int yes,
  bool enough,
  int? yesPct,
});

/// One kind of message over the last 60 days.
typedef KindOutcome = ({
  String kind,
  int sent,
  int replied,
  int acted,
  int dismissed,
});

/// One trending video.
typedef WeekTrend = ({
  String url,
  String platform,
  String title,
  String summary,
});

int _int(Object? v) => (v as num?)?.toInt() ?? 0;

/// Reads `zad_memory_accuracy`; null when the server answered nothing.
MemoryAccuracy? memoryAccuracyFromJson(Object? json) => json is Map
    ? (
        asked: _int(json['asked']),
        answered: _int(json['answered']),
        yes: _int(json['yes']),
        enough: json['enough'] == true,
        yesPct: (json['yes_pct'] as num?)?.round(),
      )
    : null;

/// Reads `zad_my_kind_outcomes`.
List<KindOutcome> kindOutcomesFromJson(Object? json) => <KindOutcome>[
  if (json is List)
    for (final r in json.whereType<Map<dynamic, dynamic>>())
      if (r['kind'] case final String kind)
        (
          kind: kind,
          sent: _int(r['sent']),
          replied: _int(r['replied']),
          acted: _int(r['acted']),
          dismissed: _int(r['dismissed']),
        ),
];

/// Reads `zad_week_trends`, keeping only the trend rows: the function also
/// returns offers, which have their own gated screen. Only an https link.
List<WeekTrend> weekTrendsFromJson(Object? json) => <WeekTrend>[
  if (json is List)
    for (final r in json.whereType<Map<dynamic, dynamic>>())
      if (r['kind'] == 'trend')
        if (r['source_url'] case final String url
            when url.startsWith('https://'))
          (
            url: url,
            platform: (r['platform'] as String?) ?? '',
            title: (r['title'] as String?) ?? '',
            summary: (r['summary'] as String?) ?? '',
          ),
];
