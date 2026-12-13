/// The family emergency card as the server sends it (zad-brain
/// `emergency_card_data`). Only parses: the server decides who may be shown.
library;

/// One condition the person told zad about (allergy, diabetes...).
typedef EmergencyCondition = ({String condition, String? note});

/// One medicine.
typedef EmergencyMedicine = ({String name, String? dosage, String? doseTimes});

/// A phone number worth calling in an emergency.
typedef EmergencyPhone = ({String label, String number});

/// One person on the card.
class EmergencyPerson {
  /// Creates it.
  const new({
    required this.person,
    required this.isMe,
    required this.conditions,
    required this.medicines,
    required this.phones,
  });

  /// Their name as the server knows them.
  final String person;

  /// Whether this is the signed-in customer.
  final bool isMe;

  /// Allergies and chronic conditions.
  final List<EmergencyCondition> conditions;

  /// Active medicines.
  final List<EmergencyMedicine> medicines;

  /// Emergency and doctor numbers; the label is `emergency` or `doctor`.
  final List<EmergencyPhone> phones;

  /// Nothing recorded for this person.
  bool get isEmpty => conditions.isEmpty && medicines.isEmpty && phones.isEmpty;
}

/// The whole card.
class EmergencyCard {
  /// Creates it.
  const new({
    required this.generatedAt,
    required this.ambulance,
    required this.people,
  });

  /// Reads the server's `card` object; null when it is not one.
  static EmergencyCard? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final when = DateTime.tryParse('${raw['generated_at']}');
    final people = raw['people'];
    if (when == null || people is! List) return null;
    String? text(Object? v) {
      final s = v is String ? v.trim() : '';
      return s.isEmpty ? null : s;
    }

    List<T> list<T>(Object? v, T? Function(Map<dynamic, dynamic>) f) => <T>[
      if (v is List)
        for (final e in v)
          if (e is Map) ?f(e),
    ];

    return EmergencyCard(
      generatedAt: when,
      ambulance: text(raw['ambulance']),
      people: <EmergencyPerson>[
        for (final p in people)
          if (p is Map && text(p['person']) != null)
            EmergencyPerson(
              person: text(p['person'])!,
              isMe: p['is_me'] == true,
              conditions: list<EmergencyCondition>(
                p['conditions'],
                (c) => text(c['condition']) == null
                    ? null
                    : (condition: text(c['condition'])!, note: text(c['note'])),
              ),
              medicines: list<EmergencyMedicine>(
                p['medicines'],
                (m) => text(m['name']) == null
                    ? null
                    : (
                        name: text(m['name'])!,
                        dosage: text(m['dosage']),
                        doseTimes: text(m['dose_times']),
                      ),
              ),
              phones: list<EmergencyPhone>(
                p['phones'],
                (n) => text(n['number']) == null
                    ? null
                    : (
                        label: text(n['label']) ?? '',
                        number: text(n['number'])!,
                      ),
              ),
            ),
      ],
    );
  }

  /// Back to the server's shape, for the offline copy.
  Map<String, dynamic> toJson() => <String, dynamic>{
    'generated_at': generatedAt.toUtc().toIso8601String(),
    'ambulance': ambulance,
    'people': <Map<String, dynamic>>[
      for (final p in people)
        <String, dynamic>{
          'person': p.person,
          'is_me': p.isMe,
          'conditions': <Map<String, dynamic>>[
            for (final c in p.conditions)
              <String, dynamic>{'condition': c.condition, 'note': c.note},
          ],
          'medicines': <Map<String, dynamic>>[
            for (final m in p.medicines)
              <String, dynamic>{
                'name': m.name,
                'dosage': m.dosage,
                'dose_times': m.doseTimes,
              },
          ],
          'phones': <Map<String, dynamic>>[
            for (final n in p.phones)
              <String, dynamic>{'label': n.label, 'number': n.number},
          ],
        },
    ],
  };

  /// When the server built it.
  final DateTime generatedAt;

  /// The ambulance number for the country the customer is in, if known.
  final String? ambulance;

  /// Me first, then the people I look after and the family who shared.
  final List<EmergencyPerson> people;
}
