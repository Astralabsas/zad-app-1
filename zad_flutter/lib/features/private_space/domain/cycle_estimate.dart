/// The next period, estimated on the phone from the logged start days. An
/// estimate with a range: not contraception, fertility or diagnosis.
library;

/// Gaps outside this are a missed log or a double entry, not a cycle.
const int _shortest = 15;
const int _longest = 60;

/// Days past the end of the range before it counts as late.
const int kLateAfterDays = 7;

/// How many days before the range the supplies reminder rings.
const int kSupplyLeadDays = 3;

/// The estimate.
class CycleEstimate {
  /// Creates it.
  const new({
    required this.from,
    required this.expected,
    required this.to,
    required this.cycles,
  });

  /// The earliest likely first day.
  final DateTime from;

  /// The middle of the range.
  final DateTime expected;

  /// The latest likely first day.
  final DateTime to;

  /// How many logged cycles it rests on.
  final int cycles;

  /// Well past the range with nothing logged.
  bool isLate(DateTime today) => today.difference(to).inDays > kLateAfterDays;

  /// The day the supplies reminder belongs to.
  DateTime get supplyDay =>
      from.subtract(const Duration(days: kSupplyLeadDays));
}

/// Null until two starts a plausible cycle apart are logged. Uses the last six
/// cycles: the middle length, and a range at least two days either side.
CycleEstimate? estimateCycle(Iterable<DateTime> starts) {
  final days = <DateTime>{
    for (final s in starts) DateTime.utc(s.year, s.month, s.day),
  }.toList()..sort();
  final all = <int>[
    for (var i = 1; i < days.length; i++)
      days[i].difference(days[i - 1]).inDays,
  ].where((n) => n >= _shortest && n <= _longest).toList();
  if (all.isEmpty) return null;
  final recent = all.sublist(all.length > 6 ? all.length - 6 : 0)..sort();
  final mid = recent.length ~/ 2;
  final median = recent.length.isOdd
      ? recent[mid]
      : ((recent[mid - 1] + recent[mid]) / 2).round();
  final low = recent.first < median - 2 ? recent.first : median - 2;
  final high = recent.last > median + 2 ? recent.last : median + 2;
  DateTime after(int n) => days.last.add(Duration(days: n));
  return CycleEstimate(
    from: after(low),
    expected: after(median),
    to: after(high),
    cycles: recent.length,
  );
}
