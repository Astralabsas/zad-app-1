/// بند ٥٠: السكر والأنسولين — the models and the fixed rules. Pure Dart.
///
/// Zad does not diagnose, never computes or suggests an insulin dose, and
/// never forbids food. The danger decision is [dangerOf]: the patient's own
/// limits (from their doctor) and nothing else — no default limits exist.
library;

/// The meter's unit, chosen once.
enum GlucoseUnit {
  /// mg/dL.
  mgDl('mg_dl', 'mg/dL'),

  /// mmol/L.
  mmolL('mmol_l', 'mmol/L');

  new(this.wire, this.label);

  /// Stored value.
  final String wire;

  /// Shown beside every number.
  final String label;

  /// Reads [wire]; null when not chosen or unknown.
  static GlucoseUnit? of(Object? wire) =>
      values.where((u) => u.wire == wire).firstOrNull;
}

/// Which side of the patient's limits a reading is on.
enum GlucoseDanger {
  /// At or under the low limit.
  low,

  /// At or over the high limit.
  high,
}

/// mg/dL in one mmol/L.
const double kMgDlPerMmol = 18.016;

/// [value] in [from], expressed in [to].
double convertGlucose(double value, GlucoseUnit from, GlucoseUnit to) =>
    from == to
    ? value
    : from == GlucoseUnit.mmolL
    ? value * kMgDlPerMmol
    : value / kMgDlPerMmol;

/// The one danger rule (mirrored by `zad_glucose_danger` on the server).
///
/// Null limits never alert: the app says the alert is off and asks for them.
GlucoseDanger? dangerOf(double value, GlucoseUnit unit, GlucoseSettings s) {
  final own = s.unit;
  if (own == null) return null;
  final v = convertGlucose(value, unit, own);
  final low = s.low;
  final high = s.high;
  if (low != null && v <= low) return GlucoseDanger.low;
  if (high != null && v >= high) return GlucoseDanger.high;
  return null;
}

/// Outside what a meter usually shows: asked about before saving.
bool isUnusualGlucose(double value, GlucoseUnit unit) => switch (unit) {
  GlucoseUnit.mgDl => value < 40 || value > 450,
  GlucoseUnit.mmolL => value < 2.2 || value > 25,
};

/// A number typed with Western or Arabic digits and either decimal mark;
/// null for anything else.
double? parseHealthNumber(String text) {
  const arabic = '٠١٢٣٤٥٦٧٨٩'; // l10n: data
  const persian = '۰۱۲۳۴۵۶۷۸۹'; // l10n: data
  final b = StringBuffer();
  for (final c in text.trim().split('')) {
    final a = arabic.indexOf(c);
    final p = persian.indexOf(c);
    b.write(
      a >= 0
          ? '$a'
          : p >= 0
          ? '$p'
          : c == '٫' || // l10n: data
                c ==
                    ',' // l10n: data
          ? '.'
          : c,
    );
  }
  final v = double.tryParse(b.toString());
  return v == null || v <= 0 || !v.isFinite ? null : v;
}

/// Whether [value] can be stored at all (the server's hard bounds).
bool isStorableGlucose(double value, GlucoseUnit unit) =>
    value > 0 && value <= (unit == GlucoseUnit.mmolL ? 85 : 1500);

DateTime? _time(Object? v) => v is String ? DateTime.tryParse(v) : null;
double? _num(Object? v) => (v as num?)?.toDouble();
String? _text(Object? v) => v is String && v.trim().isNotEmpty ? v : null;

/// A SQL `time` (`23:00:00`) as minutes after midnight.
int? _minutesOfDay(Object? v) {
  final m = v is String ? RegExp(r'^(\d{2}):(\d{2})').firstMatch(v) : null;
  return m == null ? null : int.parse(m[1]!) * 60 + int.parse(m[2]!);
}

/// The patient's own settings.
class GlucoseSettings {
  /// Creates settings.
  const new({
    this.enabled = false,
    this.unit,
    this.high,
    this.low,
    this.doctorInstructions,
    this.doctorPhone,
    this.emergencyPhone,
    this.contactPhone,
    this.mealCheckMinutes,
    this.hba1cEveryMonths = 3,
    this.lastHba1c,
    this.nextCheckup,
    this.sleepInPatterns = false,
  });

  /// Reads the server's row.
  factory fromJson(Map<String, dynamic> j) => GlucoseSettings(
    enabled: j['enabled'] == true,
    unit: GlucoseUnit.of(j['unit']),
    high: _num(j['high_limit']),
    low: _num(j['low_limit']),
    doctorInstructions: _text(j['doctor_instructions']),
    doctorPhone: _text(j['doctor_phone']),
    emergencyPhone: _text(j['emergency_phone']),
    contactPhone: _text(j['contact_phone']),
    mealCheckMinutes: (j['meal_check_minutes'] as num?)?.toInt(),
    hba1cEveryMonths: (j['hba1c_every_months'] as num?)?.toInt() ?? 3,
    lastHba1c: _time(j['last_hba1c_on']),
    nextCheckup: _time(j['next_checkup_on']),
    sleepInPatterns: j['sleep_in_patterns'] == true,
  );

  /// Off until the patient turns it on.
  final bool enabled;

  /// Null until chosen.
  final GlucoseUnit? unit;

  /// The doctor's high limit; null means no high alert.
  final double? high;

  /// The doctor's low limit; null means no low alert.
  final double? low;

  /// «تعليمات دكتوري», shown exactly as written.
  final String? doctorInstructions;

  /// The doctor's number.
  final String? doctorPhone;

  /// The emergency number.
  final String? emergencyPhone;

  /// The patient's own number, for the caregiver's call button.
  final String? contactPhone;

  /// Minutes after a meal-time dose before «أكلت؟»; null means never.
  final int? mealCheckMinutes;

  /// HbA1c interval.
  final int hba1cEveryMonths;

  /// The last HbA1c test.
  final DateTime? lastHba1c;

  /// The next appointment with the doctor.
  final DateTime? nextCheckup;

  /// Opted in to compare patterns with sleep.
  final bool sleepInPatterns;

  /// Both limits are set, so the alert works both ways.
  bool get alertsReady => unit != null && low != null && high != null;
}

/// One measurement.
class GlucoseReading {
  /// Creates a reading.
  const new({
    required this.id,
    required this.value,
    required this.unit,
    required this.at,
    this.context = 'other',
    this.source = 'manual',
  });

  /// Reads the server's row.
  factory fromJson(Map<String, dynamic> j) => GlucoseReading(
    id: j['id'] as String,
    value: (j['value'] as num).toDouble(),
    unit: GlucoseUnit.of(j['unit']) ?? GlucoseUnit.mgDl,
    at: DateTime.parse(j['measured_at'] as String),
    context: j['context'] as String? ?? 'other',
    source: j['source'] as String? ?? 'manual',
  );

  /// Row id, made on the phone.
  final String id;

  /// The number.
  final double value;

  /// Its unit, shown with it.
  final GlucoseUnit unit;

  /// When it was measured.
  final DateTime at;

  /// fasting / before_meal / after_meal / bedtime / other.
  final String context;

  /// manual or photo.
  final String source;

  /// The server's shape.
  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'value': value,
    'unit': unit.wire,
    'measured_at': at.toUtc().toIso8601String(),
    'context': context,
    'source': source,
  };

  /// «120 mg/dL».
  String get shown => '${formatHealthNumber(value)} ${unit.label}';
}

/// «7» and «7.5», never «7.0».
String formatHealthNumber(double v) =>
    v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(1);

/// Meal-time or long-acting.
enum InsulinKind {
  /// Before the meal.
  meal,

  /// Long-acting.
  long;

  /// Reads the stored value.
  static InsulinKind of(Object? wire) => wire == 'long' ? long : meal;
}

/// Where the needle went.
const List<String> kInjectionSites = <String>[
  'abdomen_left',
  'abdomen_right',
  'thigh_left',
  'thigh_right',
  'arm_left',
  'arm_right',
  'buttock_left',
  'buttock_right',
];

/// One insulin as the prescription says it — entered by the patient.
class InsulinRegimen {
  /// Creates a regimen.
  const new({
    required this.id,
    required this.kind,
    required this.name,
    this.units,
    this.times = const <String>[],
    this.penOpened,
    this.penValidDays,
  });

  /// Reads the server's row.
  factory fromJson(Map<String, dynamic> j) => InsulinRegimen(
    id: j['id'] as String,
    kind: InsulinKind.of(j['insulin_kind']),
    name: j['name'] as String? ?? '',
    units: _num(j['units']),
    times: <String>[for (final t in j['times'] as List? ?? const []) '$t'],
    penOpened: _time(j['pen_opened_on']),
    penValidDays: (j['pen_valid_days'] as num?)?.toInt(),
  );

  /// Row id.
  final String id;

  /// Meal or long.
  final InsulinKind kind;

  /// As written on the prescription.
  final String name;

  /// The prescribed units, as the patient typed them.
  final double? units;

  /// «HH:MM».
  final List<String> times;

  /// When the pen or vial was opened.
  final DateTime? penOpened;

  /// Days it keeps once opened, from the leaflet.
  final int? penValidDays;

  /// The server's shape.
  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'insulin_kind': kind.name,
    'name': name,
    'units': units,
    'times': times,
    'pen_opened_on': penOpened == null ? null : dayOnly(penOpened!),
    'pen_valid_days': penValidDays,
  };

  /// The last day the open pen is within its leaflet's period.
  DateTime? get penExpiresOn => penOpened == null || penValidDays == null
      ? null
      : DateTime(
          penOpened!.year,
          penOpened!.month,
          penOpened!.day + penValidDays!,
        );
}

/// `yyyy-MM-dd`.
String dayOnly(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

/// One injection: the units actually taken.
class InsulinDose {
  /// Creates a dose.
  const new({
    required this.id,
    required this.kind,
    required this.units,
    required this.at,
    this.regimenId,
    this.site,
  });

  /// Reads the server's row.
  factory fromJson(Map<String, dynamic> j) => InsulinDose(
    id: j['id'] as String,
    kind: InsulinKind.of(j['insulin_kind']),
    units: (j['units'] as num).toDouble(),
    at: DateTime.parse(j['taken_at'] as String),
    regimenId: j['regimen_id'] as String?,
    site: j['site'] as String?,
  );

  /// Row id.
  final String id;

  /// Meal or long.
  final InsulinKind kind;

  /// What was actually injected.
  final double units;

  /// When.
  final DateTime at;

  /// The regimen it belongs to.
  final String? regimenId;

  /// One of [kInjectionSites].
  final String? site;

  /// The server's shape.
  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'insulin_kind': kind.name,
    'units': units,
    'taken_at': at.toUtc().toIso8601String(),
    'regimen_id': regimenId,
    'site': site,
  };
}

/// Everything about one patient, as `zad_glucose_overview` sends it.
class GlucoseData {
  /// Creates the data.
  const new({
    this.settings = const GlucoseSettings(),
    this.readings = const <GlucoseReading>[],
    this.regimens = const <InsulinRegimen>[],
    this.doses = const <InsulinDose>[],
    this.meals = const <DateTime>[],
    this.sleepBed,
    this.sleepWake,
    this.minor = false,
  });

  /// Reads the overview.
  factory fromJson(Map<String, dynamic> j) {
    List<Map<String, dynamic>> rows(String key) => <Map<String, dynamic>>[
      for (final r in j[key] as List? ?? const [])
        if (r is Map) Map<String, dynamic>.from(r),
    ];
    final sleep = j['sleep'] as Map?;
    return GlucoseData(
      settings: j['settings'] is Map
          ? GlucoseSettings.fromJson(
              Map<String, dynamic>.from(j['settings'] as Map),
            )
          : const GlucoseSettings(),
      readings: <GlucoseReading>[
        for (final r in rows('readings')) GlucoseReading.fromJson(r),
      ],
      regimens: <InsulinRegimen>[
        for (final r in rows('regimens')) InsulinRegimen.fromJson(r),
      ],
      doses: <InsulinDose>[
        for (final r in rows('doses')) InsulinDose.fromJson(r),
      ],
      meals: <DateTime>[
        for (final r in rows('meals')) DateTime.parse(r['eaten_at'] as String),
      ],
      sleepBed: _minutesOfDay(sleep?['bed']),
      sleepWake: _minutesOfDay(sleep?['wake']),
      minor: j['minor'] == true,
    );
  }

  /// Settings.
  final GlucoseSettings settings;

  /// Newest first.
  final List<GlucoseReading> readings;

  /// The prescription.
  final List<InsulinRegimen> regimens;

  /// Newest first.
  final List<InsulinDose> doses;

  /// «أكلت» marks.
  final List<DateTime> meals;

  /// Usual bed time in minutes after midnight, only when opted in.
  final int? sleepBed;

  /// Usual wake time in minutes after midnight, only when opted in.
  final int? sleepWake;

  /// The patient is a child.
  final bool minor;
}

/// Hours within which a second dose of the same kind is asked about
/// («سجّلت جرعة من X دقيقة، متأكد؟»). A question, never a refusal.
int duplicateWindowHours(InsulinKind kind) => kind == InsulinKind.long ? 12 : 3;

/// Minutes since the dose of [kind] already logged near [at], or null.
int? duplicateDoseMinutes(
  Iterable<InsulinDose> doses,
  InsulinKind kind,
  DateTime at,
) {
  int? nearest;
  for (final d in doses.where((d) => d.kind == kind)) {
    final m = at.difference(d.at).inMinutes.abs();
    if (m < duplicateWindowHours(kind) * 60 &&
        (nearest == null || m < nearest)) {
      nearest = m;
    }
  }
  return nearest;
}

/// When to ask «أكلت؟» after [dose]: only a meal-time dose, only with the
/// patient's own delay, and only while no meal is marked from 30 minutes
/// before the dose on. Never for long-acting.
DateTime? mealCheckAt(
  InsulinDose dose,
  GlucoseSettings settings,
  Iterable<DateTime> meals,
) {
  final minutes = settings.mealCheckMinutes;
  if (dose.kind != InsulinKind.meal || minutes == null) return null;
  final from = dose.at.subtract(const Duration(minutes: 30));
  if (meals.any((m) => !m.isBefore(from))) return null;
  return dose.at.add(Duration(minutes: minutes));
}

/// The newest meal-time dose's «أكلت؟» moment, or null when there is none to
/// ask. Long-acting doses are never looked at.
DateTime? pendingMealCheck(GlucoseData data) {
  final dose = data.doses
      .where((d) => d.kind == InsulinKind.meal)
      .fold<InsulinDose?>(
        null,
        (a, b) => a == null || b.at.isAfter(a.at) ? b : a,
      );
  return dose == null ? null : mealCheckAt(dose, data.settings, data.meals);
}

/// Whether the screen asks it now: due, and not older than four hours.
bool mealQuestionDue(GlucoseData data, DateTime now) {
  final at = pendingMealCheck(data);
  return at != null &&
      !now.isBefore(at) &&
      now.difference(at) < const Duration(hours: 4);
}
