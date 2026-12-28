/// Car maintenance on the maintenance world: each car, its odometer reading
/// and its items (oil, tyres, battery, insurance, licence).
///
/// The rows come ready from `zad_my_cars` — what is due, by date and by km, is
/// decided there. This only words it. Nothing is prefilled that the customer
/// did not enter: an empty field is unknown.
library;

import 'package:flutter/material.dart';
import 'package:zad/core/design/components/zad_field_dialog.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/bank/domain/bank_notification.dart';
import 'package:zad/shared/worlds/art/art.dart';
import 'package:zad/shared/worlds/world_card.dart';
import 'package:zad/shared/worlds/world_row.dart';

/// The five items, in the order they are listed.
const List<String> carTasks = <String>[
  'oil',
  'tyres',
  'battery',
  'insurance',
  'licence',
];

/// Whether [task] ends on a date the customer reads off a paper, rather than
/// being serviced every so often.
bool isRenewal(String task) => task == 'insurance' || task == 'licence';

String _label(ZadL10n l, String task) => switch (task) {
  'oil' => l.carTaskOil,
  'tyres' => l.carTaskTyres,
  'battery' => l.carTaskBattery,
  'insurance' => l.carTaskInsurance,
  _ => l.carTaskLicence,
};

int? _int(Object? v) => (v as num?)?.toInt();

/// The line under an item, and its colour.
(Color, String) carTaskStatus(
  ZadL10n l,
  Map<String, dynamic> task,
  int? reading,
) {
  final lines = <String>[];
  final date = task['due_date'] as String?;
  final dateState = task['date_state'] as String?;
  final kmState = task['km_state'] as String?;
  final dueKm = _int(task['due_km']);
  final left = _int(task['km_left']);
  if (date != null) {
    final over = dateState == 'overdue';
    lines.add(
      isRenewal('${task['task']}')
          ? (over ? l.carExpiredOn(date) : l.carExpiresOn(date))
          : (over ? l.carWasDueOn(date) : l.carDueOn(date)),
    );
  }
  if (kmState != null && dueKm != null && left != null && reading != null) {
    lines.add(
      kmState == 'overdue'
          ? l.carKmOver(dueKm, reading)
          : l.carKmLeft(left, dueKm, reading),
    );
  } else if (task['interval_km'] != null) {
    lines.add(l.carKmNeeds);
  }
  final states = <String?>[dateState, kmState];
  final color = states.contains('overdue')
      ? ZadColors.terracottaRust
      : states.contains('soon')
      ? ZadColors.mustardOchre
      : ZadColors.inkMuted;
  return (color, lines.isEmpty ? l.carUnknown : lines.join('\n'));
}

/// One write the card asks for: a door kind and its payload.
typedef CarWrite = void Function(String kind, Map<String, dynamic> payload);

/// Opens the add-a-car dialog and writes through [onWrite] when saved.
Future<void> showAddCarDialog(
  BuildContext context,
  CarWrite onWrite, {
  String? initialName,
}) async {
  final l = context.l10n;
  final values = await _ask(context, l.carAdd, <_Field>[
    _Field(l.carName, initial: initialName),
    _Field(l.carOdometer, number: true),
  ]);
  if (values == null || values[0].isEmpty) return;
  onWrite('maintenance.added', <String, dynamic>{
    'name': values[0],
    'is_car': true,
    if (values[1].isNotEmpty) 'odometer_km': int.tryParse(values[1]),
  });
}

/// The cars card.
class CarsCard extends StatelessWidget {
  /// Creates the card over `zad_my_cars().cars`.
  const new({
    required this.cars,
    required this.todayIso,
    required this.onWrite,
    super.key,
  });

  /// The cars.
  final List<Map<String, dynamic>> cars;

  /// Today in the account's zone, for «done today».
  final String todayIso;

  /// Sends a write through the one door.
  final CarWrite onWrite;

  void _patch(Object? id, Map<String, dynamic> patch) => onWrite(
    'maintenance.updated',
    <String, dynamic>{'item_id': id, 'patch': patch},
  );

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return ZadWorldCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          ZadWorldRow(
            leading: ZadWorldTile(
              color: ZadColors.inkMuted,
              child: ZadArt.icon(ZadIconArt.car, size: 30),
            ),
            title: l.carsTitle,
            subtitle: l.carsHint,
          ),
          for (final car in cars) ...<Widget>[
            const ZadWorldDivider(),
            ..._car(context, car),
          ],
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              style: TextButton.styleFrom(minimumSize: const Size(0, 44)),
              onPressed: () => _addCar(context),
              icon: const Icon(ZadIcons.add, size: 18),
              label: Text(l.carAdd),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _car(BuildContext context, Map<String, dynamic> car) {
    final l = context.l10n;
    final name = '${car['name']}';
    final reading = _int(car['odometer_km']);
    final date = car['odometer_date'] as String?;
    final tasks = <Map<String, dynamic>>[
      for (final t in (car['tasks'] as List<dynamic>? ?? const <dynamic>[]))
        Map<String, dynamic>.from(t as Map),
    ];
    final missing = <String>[
      for (final t in carTasks)
        if (!tasks.any((r) => r['task'] == t)) t,
    ];
    return <Widget>[
      Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(name, style: ZadType.titleMedium),
                Text(
                  reading == null
                      ? l.carReadingUnknown
                      : date == null
                      ? l.carReadingNoDate(reading)
                      : l.carReading(reading, date),
                  style: ZadType.labelSmall.copyWith(color: ZadColors.inkMuted),
                ),
              ],
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(0, 44)),
            onPressed: () => _reading(context, car),
            child: Text(l.carUpdateReading),
          ),
          IconButton(
            tooltip: l.carDelete,
            style: IconButton.styleFrom(minimumSize: const Size(44, 44)),
            onPressed: () => _delete(context, car),
            icon: Icon(ZadIcons.delete, size: 18, color: ZadColors.inkMuted),
          ),
        ],
      ),
      for (final task in tasks) _task(context, task, reading),
      if (missing.isNotEmpty)
        Wrap(
          spacing: ZadSpacing.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            Text(
              l.carAddTask,
              style: ZadType.labelSmall.copyWith(color: ZadColors.inkMuted),
            ),
            for (final t in missing)
              ActionChip(
                key: ValueKey<String>('add-$t-${car['id']}'),
                materialTapTargetSize: MaterialTapTargetSize.padded,
                label: Text(_label(l, t)),
                onPressed: () => _editTask(context, car['id'], t, null),
              ),
          ],
        ),
    ];
  }

  Widget _task(BuildContext context, Map<String, dynamic> task, int? reading) {
    final l = context.l10n;
    final kind = '${task['task']}';
    final (color, status) = carTaskStatus(l, task, reading);
    return Padding(
      padding: const EdgeInsets.only(top: ZadSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(_label(l, kind), style: ZadType.titleSmall),
          Text(
            status,
            style: ZadType.labelSmall.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: <Widget>[
              if (!isRenewal(kind))
                TextButton(
                  style: TextButton.styleFrom(minimumSize: const Size(0, 44)),
                  onPressed: () => _done(context, task['id']),
                  child: Text(l.carDoneToday),
                ),
              TextButton(
                style: TextButton.styleFrom(minimumSize: const Size(0, 44)),
                onPressed: () => _editTask(context, null, kind, task),
                child: Text(l.carEdit),
              ),
              IconButton(
                tooltip: l.maintDelete,
                style: IconButton.styleFrom(minimumSize: const Size(44, 44)),
                onPressed: () => onWrite(
                  'maintenance.deleted',
                  <String, dynamic>{'item_id': task['id']},
                ),
                icon: Icon(
                  ZadIcons.delete,
                  size: 18,
                  color: ZadColors.inkMuted,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _addCar(BuildContext context) =>
      showAddCarDialog(context, onWrite);

  Future<void> _reading(BuildContext context, Map<String, dynamic> car) async {
    final l = context.l10n;
    final old = _int(car['odometer_km']);
    final values = await _ask(context, '${car['name']}', <_Field>[
      _Field(l.carOdometer, number: true, initial: old?.toString()),
    ]);
    if (values == null) return;
    final km = int.tryParse(values[0]);
    // Saving the same number again is still a reading: it is dated today.
    if (km == null && old == null) return;
    _patch(car['id'], <String, dynamic>{'odometer_km': km});
  }

  Future<void> _done(BuildContext context, Object? id) async {
    final l = context.l10n;
    final values = await _ask(context, l.carDoneToday, <_Field>[
      _Field(l.carDoneKm, number: true),
    ]);
    if (values == null) return;
    _patch(id, <String, dynamic>{
      'last_service_date': todayIso,
      'last_service_km': int.tryParse(values[0]),
    });
  }

  /// Adds [kind] to [carId], or edits [task] when there is one.
  Future<void> _editTask(
    BuildContext context,
    Object? carId,
    String kind,
    Map<String, dynamic>? task,
  ) async {
    final l = context.l10n;
    final keys = isRenewal(kind)
        ? <String>['due_date']
        : <String>[
            'service_interval_days',
            'interval_km',
            'last_service_date',
            'last_service_km',
          ];
    final old = <String>[for (final k in keys) '${task?[k] ?? ''}'];
    final values = await _ask(context, _label(l, kind), <_Field>[
      for (final (i, k) in keys.indexed)
        _Field(
          switch (k) {
            'due_date' => l.carDueDate,
            'service_interval_days' => l.carIntervalDays,
            'interval_km' => l.carIntervalKm,
            'last_service_date' => l.carLastDate,
            _ => l.carLastKm,
          },
          number: !k.endsWith('date'),
          initial: old[i],
        ),
    ]);
    if (values == null) return;
    // Empty means unknown; a date goes as written and the door checks it.
    Object? value(int i) => values[i].isEmpty
        ? null
        : keys[i].endsWith('date')
        ? values[i]
        : int.tryParse(values[i]);
    if (task == null) {
      onWrite('maintenance.added', <String, dynamic>{
        'car_id': carId,
        'car_task': kind,
        for (var i = 0; i < keys.length; i++)
          if (value(i) != null) keys[i]: value(i),
      });
      return;
    }
    final patch = <String, dynamic>{
      for (var i = 0; i < keys.length; i++)
        if (values[i] != old[i]) keys[i]: value(i),
    };
    // The date and its odometer describe one visit: the door drops the km of
    // an older visit when only the date moves.
    if (patch.containsKey('last_service_date')) {
      patch['last_service_km'] = value(keys.indexOf('last_service_km'));
    }
    if (patch.isNotEmpty) _patch(task['id'], patch);
  }

  Future<void> _delete(BuildContext context, Map<String, dynamic> car) async {
    final l = context.l10n;
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.carDelete),
        content: Text(l.carDeleteConfirm('${car['name']}')),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l.carCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l.maintDelete),
          ),
        ],
      ),
    );
    if (sure != true) return;
    onWrite('maintenance.deleted', <String, dynamic>{'item_id': car['id']});
  }
}

class _Field {
  const new(this.label, {this.number = false, this.initial});

  final String label;
  final bool number;
  final String? initial;
}

/// The values typed, trimmed, Arabic digits read as Latin; null on cancel.
Future<List<String>?> _ask(
  BuildContext context,
  String title,
  List<_Field> fields,
) => showFieldDialog<List<String>>(
  context: context,
  initial: <String>[for (final f in fields) f.initial ?? ''],
  builder: (context, controllers) {
    final l = context.l10n;
    return AlertDialog(
      title: Text(title, style: ZadType.titleLarge),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (final (i, f) in fields.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: ZadSpacing.md),
                child: TextField(
                  controller: controllers[i],
                  keyboardType: f.number
                      ? TextInputType.number
                      : TextInputType.text,
                  decoration: InputDecoration(
                    labelText: f.label,
                    border: const OutlineInputBorder(),
                  ),
                ),
              ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l.carCancel),
        ),
        FilledButton(
          onPressed: () {
            final values = <String>[
              for (final c in controllers) normalizeDigits(c.text.trim()),
            ];
            // A number that does not read must not be saved as «unknown».
            for (final (i, f) in fields.indexed) {
              if (f.number &&
                  values[i].isNotEmpty &&
                  int.tryParse(values[i]) == null) {
                return;
              }
            }
            Navigator.of(context).pop(values);
          },
          child: Text(l.carSave),
        ),
      ],
    );
  },
);
