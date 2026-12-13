/// 2.10: general follow-up checks per declared condition. Mirrors
/// `supabase/functions/_shared/carePlans.ts`; a reminder to ask the doctor,
/// never advice, a dose or a target.
library;

/// One follow-up check.
class CareCheck {
  /// Creates one.
  const new(this.key, this.condition, this.everyDays);

  /// Same key as the server catalogue.
  final String key;

  /// The condition that brings it.
  final String condition;

  /// Usual gap in days.
  final int everyDays;

  /// When the next one is due, null when never recorded.
  DateTime? nextDue(DateTime? lastDone) =>
      lastDone?.add(Duration(days: everyDays));

  /// Never recorded or past its date.
  bool isDue(DateTime? lastDone, DateTime now) {
    final next = nextDue(lastDone);
    return next == null || !next.isAfter(now);
  }
}

/// Per condition, in screen order.
const List<CareCheck> careCatalog = <CareCheck>[
  CareCheck('hba1c', 'diabetes', 90),
  CareCheck('eye', 'diabetes', 365),
  CareCheck('kidney_urine', 'diabetes', 365),
  CareCheck('foot', 'diabetes', 365),
  CareCheck('lipids', 'diabetes', 365),
  CareCheck('home_bp', 'hypertension', 7),
  CareCheck('kidney', 'hypertension', 365),
  CareCheck('lipids', 'cholesterol', 180),
  CareCheck('tsh', 'thyroid', 180),
  CareCheck('kidney_function', 'kidney', 180),
];

/// The checks for the declared conditions, a shared key once.
List<CareCheck> careFor(Set<String> conditions) {
  final seen = <String>{};
  return <CareCheck>[
    for (final c in careCatalog)
      if (conditions.contains(c.condition) && seen.add(c.key)) c,
  ];
}
