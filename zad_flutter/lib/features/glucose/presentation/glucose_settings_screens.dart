/// «إعدادات المتابعة», the prescription form and «مين يشوف».
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/glucose/presentation/glucose_dialogs.dart';
import 'package:zad/shared/glucose/application/glucose_controller.dart';
import 'package:zad/shared/glucose/data/glucose_repository.dart';
import 'package:zad/shared/glucose/domain/glucose.dart';

/// Runs a write that needs the network and says so when it did not go.
Future<bool> tryGlucoseWrite(
  BuildContext context,
  Future<void> Function() write,
) async {
  try {
    await write();
    return true;
  } on Object catch (e) {
    debugPrint('glucose write failed: $e');
    if (context.mounted) {
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(context.l10n.glSaveFailed)));
    }
    return false;
  }
}

/// A date that can be set or cleared.
class _DateRow extends StatelessWidget {
  const new({required this.label, required this.date, required this.onChanged});

  final String label;
  final DateTime? date;
  final ValueChanged<DateTime?> onChanged;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(label),
    subtitle: Text(
      date == null
          ? context.l10n.glNotSet
          : DateFormat('d/M/y', context.dateLocale).format(date!),
    ),
    trailing: date == null
        ? const Icon(Icons.calendar_today)
        : IconButton(
            tooltip: context.l10n.glClear,
            onPressed: () => onChanged(null),
            icon: const Icon(Icons.close),
          ),
    onTap: () async {
      final picked = await showDatePicker(
        context: context,
        initialDate: date ?? DateTime.now(),
        firstDate: DateTime(2020),
        lastDate: DateTime(2100),
      );
      if (picked != null) onChanged(picked);
    },
  );
}

/// The limits, the doctor's words and the reminders.
class GlucoseSettingsScreen extends ConsumerStatefulWidget {
  /// Creates it; [childId] edits a child's settings as the guardian.
  const new({required this.settings, this.childId, super.key});

  /// What is saved now.
  final GlucoseSettings settings;

  /// The child, when a guardian is editing.
  final String? childId;

  @override
  ConsumerState<GlucoseSettingsScreen> createState() => _SettingsState();
}

class _SettingsState extends ConsumerState<GlucoseSettingsScreen> {
  late final GlucoseSettings _s = widget.settings;
  late GlucoseUnit? _unit = _s.unit;
  late final TextEditingController _high = _field(_s.high);
  late final TextEditingController _low = _field(_s.low);
  late final _instructions = TextEditingController(text: _s.doctorInstructions);
  late final _doctor = TextEditingController(text: _s.doctorPhone);
  late final _emergency = TextEditingController(text: _s.emergencyPhone);
  late final _contact = TextEditingController(text: _s.contactPhone);
  late final _meal = TextEditingController(
    text: _s.mealCheckMinutes?.toString() ?? '',
  );
  late final _hba1c = TextEditingController(text: '${_s.hba1cEveryMonths}');
  late DateTime? _lastHba1c = _s.lastHba1c;
  late DateTime? _checkup = _s.nextCheckup;
  late bool _sleep = _s.sleepInPatterns;
  String? _error;

  TextEditingController _field(double? v) =>
      TextEditingController(text: v == null ? '' : formatHealthNumber(v));

  @override
  void dispose() {
    for (final c in <TextEditingController>[
      _high,
      _low,
      _instructions,
      _doctor,
      _emergency,
      _contact,
      _meal,
      _hba1c,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final l = context.l10n;
    final high = parseHealthNumber(_high.text);
    final low = parseHealthNumber(_low.text);
    final meal = parseHealthNumber(_meal.text)?.round();
    final every = parseHealthNumber(_hba1c.text)?.round() ?? 3;
    final unit = _unit;
    final typed = <(String, double?)>[(_high.text, high), (_low.text, low)];
    if (unit == null ||
        typed.any((t) => t.$1.trim().isNotEmpty && t.$2 == null) ||
        (high != null && low != null && high <= low) ||
        (high != null && !isStorableGlucose(high, unit)) ||
        (low != null && !isStorableGlucose(low, unit))) {
      setState(() => _error = l.glLimitsInvalid);
      return;
    }
    if ((meal != null && (meal < 15 || meal > 360)) ||
        every < 1 ||
        every > 12) {
      setState(() => _error = l.glRemindersInvalid);
      return;
    }
    final ok = await tryGlucoseWrite(
      context,
      () => ref.read(glucoseControllerProvider.notifier).commit(
        'health.glucose_settings_set',
        <String, dynamic>{
          'for_user': ?widget.childId,
          'unit': unit.wire,
          'high': high,
          'low': low,
          'doctor_instructions': _instructions.text,
          'doctor_phone': _doctor.text,
          'emergency_phone': _emergency.text,
          'contact_phone': _contact.text,
          'meal_check_minutes': meal,
          'hba1c_every_months': every,
          'last_hba1c_on': _lastHba1c == null ? null : dayOnly(_lastHba1c!),
          'next_checkup_on': _checkup == null ? null : dayOnly(_checkup!),
          'sleep_in_patterns': _sleep,
        },
      ),
    );
    if (ok && mounted) Navigator.pop(context);
  }

  Widget _input(
    TextEditingController c,
    String label, {
    TextInputType? keyboard,
    int lines = 1,
    String? suffix,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: ZadSpacing.md),
    child: TextField(
      controller: c,
      keyboardType: keyboard,
      minLines: lines,
      maxLines: lines == 1 ? 1 : 6,
      decoration: InputDecoration(labelText: label, suffixText: suffix),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    const number = TextInputType.numberWithOptions(decimal: true);
    return Scaffold(
      appBar: AppBar(title: Text(l.glSettings)),
      body: ListView(
        padding: const EdgeInsets.all(ZadSpacing.gutter),
        children: <Widget>[
          Text(l.glUnit, style: ZadType.titleSmall),
          Wrap(
            spacing: ZadSpacing.sm,
            children: <Widget>[
              for (final u in GlucoseUnit.values)
                ChoiceChip(
                  label: Text(u.label),
                  selected: _unit == u,
                  onSelected: (_) => setState(() {
                    // Limits written in the other unit are not carried over.
                    if (_unit != null && _unit != u) {
                      _high.clear();
                      _low.clear();
                    }
                    _unit = u;
                  }),
                ),
            ],
          ),
          const SizedBox(height: ZadSpacing.md),
          Text(l.glLimitsFromDoctor),
          const SizedBox(height: ZadSpacing.sm),
          _input(_low, l.glLowLimit, keyboard: number, suffix: _unit?.label),
          _input(_high, l.glHighLimit, keyboard: number, suffix: _unit?.label),
          _input(_instructions, l.glDoctorInstructions, lines: 3),
          _input(_doctor, l.glDoctorPhone, keyboard: TextInputType.phone),
          _input(_emergency, l.glEmergencyPhone, keyboard: TextInputType.phone),
          _input(_contact, l.glContactPhone, keyboard: TextInputType.phone),
          _input(_meal, l.glMealCheckMinutes, keyboard: number),
          _input(_hba1c, l.glHba1cEvery, keyboard: number),
          _DateRow(
            label: l.glLastHba1c,
            date: _lastHba1c,
            onChanged: (d) => setState(() => _lastHba1c = d),
          ),
          _DateRow(
            label: l.glNextCheckup,
            date: _checkup,
            onChanged: (d) => setState(() => _checkup = d),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l.glSleepOptIn),
            value: _sleep,
            onChanged: (v) => setState(() => _sleep = v),
          ),
          if (_error != null)
            Text(
              _error!,
              style: ZadType.bodyMedium.copyWith(
                color: Theme.of(context).colorScheme.error,
              ),
            ),
          const SizedBox(height: ZadSpacing.md),
          FilledButton(onPressed: _save, child: Text(l.glSave)),
        ],
      ),
    );
  }
}

/// The prescription's insulin, as the patient reads it off the paper.
class RegimenScreen extends ConsumerStatefulWidget {
  /// Creates it.
  const new({this.regimen, super.key});

  /// The one being edited, or null for a new one.
  final InsulinRegimen? regimen;

  @override
  ConsumerState<RegimenScreen> createState() => _RegimenState();
}

class _RegimenState extends ConsumerState<RegimenScreen> {
  late final InsulinRegimen? _r = widget.regimen;
  late InsulinKind _kind = _r?.kind ?? InsulinKind.meal;
  late final _name = TextEditingController(text: _r?.name);
  late final _units = TextEditingController(
    text: _r?.units == null ? '' : formatHealthNumber(_r!.units!),
  );
  late final List<String> _times = <String>[...?_r?.times];
  late DateTime? _opened = _r?.penOpened;
  late final _days = TextEditingController(
    text: _r?.penValidDays?.toString() ?? '',
  );

  @override
  void dispose() {
    _name.dispose();
    _units.dispose();
    _days.dispose();
    super.dispose();
  }

  Future<void> _addTime() async {
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );
    if (t == null) return;
    final wire =
        '${t.hour.toString().padLeft(2, '0')}:'
        '${t.minute.toString().padLeft(2, '0')}';
    if (!_times.contains(wire)) setState(() => _times.add(wire));
  }

  Future<void> _write(String kind, Map<String, dynamic> payload) async {
    final ok = await tryGlucoseWrite(
      context,
      () => ref.read(glucoseControllerProvider.notifier).commit(kind, payload),
    );
    if (ok && mounted) Navigator.pop(context);
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) return;
    final units = parseHealthNumber(_units.text);
    if (units != null && units > 300) return;
    final days = parseHealthNumber(_days.text)?.round();
    final row = InsulinRegimen(
      id: _r?.id ?? ref.read(glucoseRepositoryProvider).newId(),
      kind: _kind,
      name: _name.text.trim(),
      units: units,
      times: _times..sort(),
      penOpened: _opened,
      penValidDays: days != null && days <= 120 ? days : null,
    );
    await _write('health.regimen_saved', <String, dynamic>{
      ...row.toJson()..remove('id'),
      'item_id': row.id,
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    const number = TextInputType.numberWithOptions(decimal: true);
    return Scaffold(
      appBar: AppBar(title: Text(l.glRegimen)),
      body: ListView(
        padding: const EdgeInsets.all(ZadSpacing.gutter),
        children: <Widget>[
          Text(l.glFromPrescription),
          const SizedBox(height: ZadSpacing.md),
          Wrap(
            spacing: ZadSpacing.sm,
            children: <Widget>[
              for (final k in InsulinKind.values)
                ChoiceChip(
                  label: Text(insulinKindName(l, k)),
                  selected: _kind == k,
                  onSelected: (_) => setState(() => _kind = k),
                ),
            ],
          ),
          TextField(
            controller: _name,
            decoration: InputDecoration(labelText: l.glInsulinName),
          ),
          TextField(
            controller: _units,
            keyboardType: number,
            decoration: InputDecoration(labelText: l.glPrescribedUnits),
          ),
          const SizedBox(height: ZadSpacing.md),
          Wrap(
            spacing: ZadSpacing.sm,
            children: <Widget>[
              for (final t in _times)
                InputChip(
                  label: Text(t),
                  onDeleted: () => setState(() => _times.remove(t)),
                ),
              ActionChip(label: Text(l.glAddTime), onPressed: _addTime),
            ],
          ),
          _DateRow(
            label: l.glPenOpened,
            date: _opened,
            onChanged: (d) => setState(() => _opened = d),
          ),
          TextField(
            controller: _days,
            keyboardType: number,
            decoration: InputDecoration(labelText: l.glPenValidDays),
          ),
          const SizedBox(height: ZadSpacing.lg),
          FilledButton(onPressed: _save, child: Text(l.glSave)),
          if (_r != null)
            TextButton(
              onPressed: () => _write(
                'health.regimen_removed',
                <String, dynamic>{'item_id': _r.id},
              ),
              child: Text(l.glRemove),
            ),
        ],
      ),
    );
  }
}

/// «مين يشوف»: chosen by name, off by default, revoked any time.
class GlucoseSharingScreen extends ConsumerStatefulWidget {
  /// Creates it.
  const new({super.key});

  @override
  ConsumerState<GlucoseSharingScreen> createState() => _SharingState();
}

class _SharingState extends ConsumerState<GlucoseSharingScreen> {
  List<Map<String, dynamic>>? _people;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final all = await ref.read(glucoseRepositoryProvider).people();
      if (!mounted) return;
      setState(() {
        _failed = false;
        _people = <Map<String, dynamic>>[
          for (final p in all['can_choose'] as List? ?? const [])
            Map<String, dynamic>.from(p as Map),
        ];
      });
    } on Object catch (e) {
      debugPrint('glucose people failed: $e');
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _set(String id, {required bool on, required bool alerts}) async {
    await tryGlucoseWrite(
      context,
      () => ref.read(glucoseControllerProvider.notifier).commit(
        'health.viewer_set',
        <String, dynamic>{'viewer_id': id, 'on': on, 'alerts': alerts},
      ),
    );
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final people = _people;
    return Scaffold(
      appBar: AppBar(title: Text(l.glSharing)),
      body: ListView(
        padding: const EdgeInsets.all(ZadSpacing.gutter),
        children: <Widget>[
          Text(l.glSharingBody),
          const SizedBox(height: ZadSpacing.sm),
          Text(
            l.glAlertNeedsInternet,
            style: ZadType.labelSmall.copyWith(color: ZadColors.inkMuted),
          ),
          if (_failed) Text(l.glLoadFailed),
          if (people == null && !_failed)
            const Center(child: CircularProgressIndicator()),
          if (people != null && people.isEmpty) Text(l.glNoOneToChoose),
          for (final p in people ?? const <Map<String, dynamic>>[]) ...<Widget>[
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(p['name'] as String? ?? l.glUnnamed),
              subtitle: Text(l.glCanSee),
              value: p['shared'] == true,
              onChanged: (v) =>
                  _set(p['user_id'] as String, on: v, alerts: false),
            ),
            if (p['shared'] == true)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l.glGetsAlerts),
                value: p['alerts'] == true,
                onChanged: (v) =>
                    _set(p['user_id'] as String, on: true, alerts: v ?? false),
              ),
          ],
        ],
      ),
    );
  }
}
