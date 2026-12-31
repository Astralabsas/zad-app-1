/// `zad_view_analysis`: every figure of the analysis page, as the server
/// counted it. The app adds nothing up. Dates are civil days of the account,
/// never shifted by the phone's zone.
library;

/// Where a figure belongs.
enum AnalysisArea {
  /// Spending.
  money,

  /// The pantry's purchases.
  house,

  /// Doses.
  health,

  /// Appointments and tasks.
  family,

  /// What Zad did.
  zad,
}

/// The findings the app has words for. A newer one is dropped, not an error.
enum FindingId {
  /// One day took far more than its share.
  dearDay('dear_day'),

  /// A weekday that keeps costing more.
  peakWeekday('peak_weekday'),

  /// The week after pay day.
  paydayWeek('payday_week'),

  /// Where the home keeps going back.
  topPlace('top_place'),

  /// The category that moved the total most.
  categoryMoved('category_moved'),

  /// The same item at a higher price.
  priceRise('price_rise'),

  /// Many trips for a few items.
  smallTrips('small_trips'),

  /// Appointment days cost more.
  visitsCost('visits_cost'),

  /// Fewer doses recorded on days out.
  busyDoses('busy_doses'),

  /// Food thrown away.
  waste('waste');

  new(this.wire);

  /// The server's name for it.
  final String wire;
}

/// What the next finding still needs.
enum NeedId {
  /// More days of spending.
  expenses,

  /// More priced receipts.
  receipts,

  /// More days of doses.
  doses,

  /// Expenses with no category.
  labels,
}

/// An amount under a name, `n` times.
typedef AnalysisSum = ({String name, num amount, int n});

/// One day, or one week of the three months.
typedef AnalysisPoint = ({
  DateTime day,
  DateTime to,
  num spent,
  int n,
  List<AnalysisSum> top,
  int items,
  int trips,
  int due,
  int taken,
  List<String> visits,
  int tasks,
  int zad,
  String? zadSaid,
});

/// The period's figures.
typedef AnalysisTotals = ({
  num spent,
  int txns,
  num avgDay,
  int? changePct,
  ({DateTime day, num spent})? topDay,
  int items,
  int trips,
  int due,
  int taken,
  int? dosePct,
  int visits,
  int tasks,
  int zad,
  int zadDays,
  ({int items, int tasks, int zad})? prev,
});

/// A category's money.
typedef AnalysisCategory = ({
  String name,
  num amount,
  num? prev,
  int sharePct,
  List<AnalysisSum> places,
});

/// One weekday and part of the day. `dow` is ISO (Monday 1), `slot` 0..3.
typedef HeatCell = ({
  int dow,
  int slot,
  num amount,
  int n,
  int level,
  String top,
});

/// One finding, with the days it stands on.
typedef AnalysisFinding = ({
  FindingId id,
  List<AnalysisArea> link,
  Map<String, Object?> facts,
  List<DateTime> days,
});

/// How much of what the next finding needs is there.
typedef AnalysisNeed = ({NeedId id, int have, int need});

/// The whole answer.
class AnalysisView {
  const new _({
    required this.days,
    required this.step,
    required this.from,
    required this.to,
    required this.knownDays,
    required this.points,
    required this.totals,
    required this.categories,
    required this.heatFrom,
    required this.heat,
    required this.findings,
    required this.locked,
  });

  /// 7, 30 or 91.
  final int days;

  /// Days to a point: 1 or 7.
  final int step;

  /// First day.
  final DateTime from;

  /// Today.
  final DateTime to;

  /// Days since the first record.
  final int knownDays;

  /// Oldest first.
  final List<AnalysisPoint> points;

  /// The period.
  final AnalysisTotals totals;

  /// Largest first.
  final List<AnalysisCategory> categories;

  /// First day the hours count.
  final DateTime heatFrom;

  /// Cells with spending.
  final List<HeatCell> heat;

  /// Strongest first.
  final List<AnalysisFinding> findings;

  /// Closest to done first.
  final List<AnalysisNeed> locked;

  /// Null for anything that is not a whole, good answer.
  static AnalysisView? tryParse(Object? raw) {
    if (raw is! Map || raw['ok'] != true) return null;
    try {
      final period = raw['period'] as Map;
      final totals = raw['totals'] as Map;
      final heat = raw['heat'] as Map;
      final top = totals['top_day'] as Map?;
      final prev = totals['prev'] as Map?;
      final points = <AnalysisPoint>[
        for (final p in _maps(raw['points']))
          (
            day: _day(p['d']),
            to: _day(p['to']),
            spent: p['spent'] as num,
            n: _int(p['n']),
            top: _sums(p['top']),
            items: _int(p['items']),
            trips: _int(p['trips']),
            due: _int(p['due']),
            taken: _int(p['taken']),
            visits: <String>[for (final v in p['visits'] as List) '$v'],
            tasks: _int(p['tasks']),
            zad: _int(p['zad']),
            zadSaid: p['zad_said'] as String?,
          ),
      ];
      if (points.isEmpty) return null;
      return AnalysisView._(
        days: _int(period['days']),
        step: _int(period['step']),
        from: _day(period['from']),
        to: _day(period['to']),
        knownDays: _int(period['known_days']),
        points: points,
        totals: (
          spent: totals['spent'] as num,
          txns: _int(totals['txns']),
          avgDay: totals['avg_day'] as num,
          changePct: (totals['change_pct'] as num?)?.round(),
          topDay: top == null
              ? null
              : (day: _day(top['d']), spent: top['spent'] as num),
          items: _int(totals['items']),
          trips: _int(totals['trips']),
          due: _int(totals['due']),
          taken: _int(totals['taken']),
          dosePct: (totals['dose_pct'] as num?)?.round(),
          visits: _int(totals['visits']),
          tasks: _int(totals['tasks']),
          zad: _int(totals['zad']),
          zadDays: _int(totals['zad_days']),
          prev: prev == null
              ? null
              : (
                  items: _int(prev['items']),
                  tasks: _int(prev['tasks']),
                  zad: _int(prev['zad']),
                ),
        ),
        categories: <AnalysisCategory>[
          for (final c in _maps(raw['categories']))
            (
              name: c['name'] as String,
              amount: c['amount'] as num,
              prev: c['prev'] as num?,
              sharePct: (c['share_pct'] as num?)?.round() ?? 0,
              places: _sums(c['places']),
            ),
        ],
        heatFrom: _day(heat['from']),
        heat: <HeatCell>[
          for (final c in _maps(heat['cells']))
            (
              dow: _int(c['dow']),
              slot: _int(c['slot']),
              amount: c['amount'] as num,
              n: _int(c['n']),
              level: _int(c['level']).clamp(1, 4),
              top: c['top'] as String,
            ),
        ],
        findings: <AnalysisFinding>[
          for (final f in _maps(raw['findings']))
            if (FindingId.values.where((i) => i.wire == f['id']).firstOrNull
                case final id?)
              (
                id: id,
                link: <AnalysisArea>[
                  for (final a in f['link'] as List)
                    ...AnalysisArea.values.where((v) => v.name == a),
                ],
                facts: Map<String, Object?>.from(f['facts'] as Map),
                days: <DateTime>[for (final d in f['days'] as List) _day(d)],
              ),
        ],
        locked: <AnalysisNeed>[
          for (final n in _maps(raw['locked']))
            if (NeedId.values.where((i) => i.name == n['id']).firstOrNull
                case final id?)
              (id: id, have: _int(n['have']), need: _int(n['need'])),
        ],
      );
    } on Object {
      return null;
    }
  }
}

Iterable<Map<dynamic, dynamic>> _maps(Object? raw) =>
    (raw! as List<dynamic>).cast<Map<dynamic, dynamic>>();

int _int(Object? v) => (v! as num).round();

DateTime _day(Object? v) {
  final d = DateTime.parse(v! as String);
  return DateTime.utc(d.year, d.month, d.day);
}

List<AnalysisSum> _sums(Object? raw) => <AnalysisSum>[
  for (final s in _maps(raw))
    (
      name: s['t'] as String,
      amount: s['a'] as num,
      n: (s['n'] as num?)?.round() ?? 1,
    ),
];
