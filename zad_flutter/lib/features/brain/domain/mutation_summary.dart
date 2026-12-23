/// One line a person can read for one of the brain's edits, from the
/// `old`/`new` pair `zad_brain_runs.mutations` keeps.
///
/// Many tools store whole rows on both sides (`update_pharmacy_item` keeps the
/// row before and after), and the sheet printed them as JSON — ids, nulls and
/// all, the owner's screenshot of 2026-10-13. A row is now its name plus the
/// fields that actually changed, by their names.
library;

import 'dart:convert';
import 'package:zad/core/l10n/l10n.dart';

/// What changed: the thing's name, and the change itself.
typedef MutationSummary = ({String? subject, String? change});

/// The fields a row is named by, most telling first.
const List<String> _subjectKeys = <String>[
  'name',
  'title',
  'item_name',
  'item',
  'subject',
  'description',
  'merchant',
];

/// Fields shown, each with its name in the customer's words. Anything else in
/// a row is plumbing (ids, timestamps, flags) and is left out.
final Map<String, String Function(ZadL10n)> _fieldLabels =
    <String, String Function(ZadL10n)>{
      'amount': (l) => l.brFieldAmount,
      'quantity': (l) => l.brFieldQuantity,
      'qty': (l) => l.brFieldQuantity,
      'remaining_quantity': (l) => l.brFieldRemainingQty,
      'remaining_balance': (l) => l.brFieldRemaining,
      'price': (l) => l.brFieldPrice,
      'unit': (l) => l.brFieldUnit,
      'category': (l) => l.brFieldCategory,
      'kind': (l) => l.brFieldKind,
      'status': (l) => l.brFieldStatus,
      'starts_at': (l) => l.brFieldWhen,
      'run_at': (l) => l.brFieldWhen,
      'task_description': (l) => l.brFieldReminder,
      'recurrence': (l) => l.brFieldRecurrence,
      'dosage': (l) => l.brFieldDosage,
      'dose_times': (l) => l.brFieldDoseTimes,
      'daily_dose_count': (l) => l.brFieldDosesToday,
      'expiry_date': (l) => l.brFieldExpiry,
      'expires_on': (l) => l.brFieldExpiry,
      'renewal_date': (l) => l.brFieldRenewal,
      'due_day': (l) => l.brFieldDueDay,
      'billing_cycle': (l) => l.brFieldCycle,
      'is_active': (l) => l.brFieldActive,
      'for_person': (l) => l.brFieldForPerson,
      'place': (l) => l.brFieldPlace,
      'place_label': (l) => l.brFieldPlace,
      'note': (l) => l.brFieldNote,
      'notes': (l) => l.brFieldNotes,
      'expected_cost': (l) => l.brFieldExpectedCost,
      'currency': (l) => l.brFieldCurrency,
      'country': (l) => l.brFieldCountry,
      'pay_day': (l) => l.brFieldPayDay,
      'bed': (l) => l.brFieldBed,
      'wake': (l) => l.brFieldWake,
      'daily_cap': (l) => l.brFieldDailyCap,
      'length_days': (l) => l.brFieldLengthDays,
      'trade': (l) => l.brFieldTrade,
      'metric': (l) => l.brFieldMetric,
    };

final Map<String, String Function(ZadL10n)> _statusLabels =
    <String, String Function(ZadL10n)>{
      'upcoming': (l) => l.brStatusUpcoming,
      'done': (l) => l.brStatusDone,
      'cancelled': (l) => l.brStatusCancelled,
      'active': (l) => l.brStatusActive,
      'abandoned': (l) => l.brStatusAbandoned,
    };

/// At most this many fields on one line.
const int _maxFields = 3;

/// The readable form of one mutation. [toLocal] turns a UTC instant into the
/// account's civil time; Arabic when no [l] is given.
MutationSummary summarizeMutation(
  Object? old,
  Object? next, {
  required DateTime Function(DateTime utc) toLocal,
  ZadL10n? l,
}) {
  final t = l ?? zadL10nArabic;
  String value(Object? v, [String? key]) =>
      _value(v, key: key, toLocal: toLocal, l: t);

  final subject = _subjectOf(next) ?? _subjectOf(old);

  // A row on each side: only what differs.
  if (old is Map && next is Map) {
    String diff(String key) =>
        '${_fieldLabels[key]!(t)}: '
        '${t.brChange(value(old[key], key), value(next[key], key))}';
    final changed = <String>[
      for (final key in _fieldLabels.keys)
        if ((old.containsKey(key) || next.containsKey(key)) &&
            jsonEncode(old[key]) != jsonEncode(next[key]))
          diff(key),
    ];
    return (subject: subject, change: _join(changed, t) ?? t.brEdited);
  }

  // Something new: what it was created with.
  if (old == null && next is Map) {
    return (subject: subject, change: _join(_fields(next, value, t), t));
  }

  // Something removed.
  if (old is Map && next == null) {
    return (subject: subject, change: t.brRemoved);
  }

  // A plain value on at least one side; a row on the other side is read as
  // its one field that is not its name (`{item, qty}` → the qty).
  String side(Object? v) => v is Map ? _soleValue(v, value, t) : value(v);
  if (old == null) return (subject: subject, change: side(next));
  return (subject: subject, change: t.brChange(side(old), side(next)));
}

String? _subjectOf(Object? v) {
  if (v is! Map) return null;
  for (final key in _subjectKeys) {
    final s = v[key];
    if (s is String && s.trim().isNotEmpty) return s.trim();
  }
  return null;
}

List<String> _fields(
  Map<dynamic, dynamic> row,
  String Function(Object?, [String?]) value,
  ZadL10n l,
) => <String>[
  for (final key in _fieldLabels.keys)
    if (row[key] != null)
      '${_fieldLabels[key]!(l)}: ${value(row[key], key)}',
];

String _soleValue(
  Map<dynamic, dynamic> row,
  String Function(Object?, [String?]) value,
  ZadL10n l,
) {
  final rest = <MapEntry<dynamic, dynamic>>[
    for (final e in row.entries)
      if (!_subjectKeys.contains(e.key) && e.value != null) e,
  ];
  if (rest.length == 1) return value(rest.single.value, '${rest.single.key}');
  return _join(_fields(row, value, l), l) ?? '—';
}

String? _join(List<String> parts, ZadL10n l) {
  if (parts.isEmpty) return null;
  final shown = parts.take(_maxFields).join(' • ');
  final more = parts.length - _maxFields;
  return more > 0 ? l.brMore(shown, more) : shown;
}

String _value(
  Object? v, {
  required DateTime Function(DateTime utc) toLocal,
  required ZadL10n l,
  String? key,
}) => switch (v) {
  null => '—',
  true => l.brYes,
  false => l.brNo,
  final num n => n == n.roundToDouble() ? '${n.toInt()}' : '$n',
  final String s when key == 'status' => _statusLabels[s]?.call(l) ?? s,
  final String s => _instant(s, toLocal) ?? _clip(s),
  final List<dynamic> list
      when list.every((e) => e is String || e is num) =>
    _clip(
    list.join(l.memListSep),
  ),
  final List<dynamic> list => l.brItems(list.length),
  final Map<dynamic, dynamic> m => _subjectOf(m) ?? '…',
  _ => '…',
};

/// `2026-10-12T03:30:00.000Z` as `12/10 06:30` on the account's clock. A bare
/// date (`2026-10-27`) has no instant to move and stays as it is.
String? _instant(String s, DateTime Function(DateTime utc) toLocal) {
  if (!s.contains('T')) return null;
  final at = DateTime.tryParse(s);
  if (at == null) return null;
  final local = toLocal(at.toUtc());
  String two(int n) => n.toString().padLeft(2, '0');
  return '${local.day}/${local.month} ${two(local.hour)}:${two(local.minute)}';
}

String _clip(String s) => s.length <= 40 ? s : '${s.substring(0, 39)}…';
