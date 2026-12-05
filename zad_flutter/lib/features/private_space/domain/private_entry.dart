/// One thing in the private space. It exists in the clear only in memory on
/// this phone; what is stored anywhere is its encryption.
library;

/// What an entry is. The name is inside the ciphertext, never a column.
enum PrivateKind {
  /// The marker written at activation, which a recovery key is tried against.
  check,

  /// A note.
  note,

  /// A thing of one's own.
  item,

  /// A spend of one's own. Never part of the household budget.
  expense,

  /// One period: start, end, symptoms.
  cycle,
}

/// The symptom codes the cycle log offers.
const List<String> kCycleSymptoms = <String>[
  'cramps',
  'headache',
  'back_pain',
  'fatigue',
  'mood',
  'bloating',
  'nausea',
  'dizziness',
  'heavy_flow',
];

/// A civil day as `yyyy-MM-dd`.
String dayText(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

/// The day in [text] at UTC midnight, so days subtract cleanly.
DateTime? dayFrom(String? text) {
  final d = text == null ? null : DateTime.tryParse(text);
  return d == null ? null : DateTime.utc(d.year, d.month, d.day);
}

/// An entry.
class PrivateEntry {
  /// Creates it.
  const new({
    required this.id,
    required this.kind,
    this.text = '',
    this.amount,
    this.day,
    this.end,
    this.symptoms = const <String>[],
    this.severe = false,
  });

  /// Reads what [toJson] wrote.
  factory PrivateEntry.fromJson(String id, Map<String, dynamic> json) =>
      PrivateEntry(
        id: id,
        kind: PrivateKind.values.byName(json['k'] as String),
        text: json['t'] as String? ?? '',
        amount: (json['a'] as num?)?.toDouble(),
        day: dayFrom(json['d'] as String?),
        end: dayFrom(json['e'] as String?),
        symptoms: <String>[
          for (final s in json['s'] as List<dynamic>? ?? const <dynamic>[])
            s as String,
        ],
        severe: json['v'] == true,
      );

  /// The row's id, a UUID made on the phone.
  final String id;

  /// What it is.
  final PrivateKind kind;

  /// The note, the thing's name, or what was bought.
  final String text;

  /// What was spent.
  final double? amount;

  /// The day it belongs to; a period's first day.
  final DateTime? day;

  /// A period's last day.
  final DateTime? end;

  /// Codes from [kCycleSymptoms].
  final List<String> symptoms;

  /// The user marked the symptoms as severe.
  final bool severe;

  /// What gets encrypted.
  Map<String, dynamic> toJson() => <String, dynamic>{
    'k': kind.name,
    if (text.isNotEmpty) 't': text,
    'a': ?amount,
    if (day != null) 'd': dayText(day!),
    if (end != null) 'e': dayText(end!),
    if (symptoms.isNotEmpty) 's': symptoms,
    if (severe) 'v': true,
  };
}
