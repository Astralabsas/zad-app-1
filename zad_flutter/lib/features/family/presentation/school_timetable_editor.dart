/// A parent's view of a child's school timetable: the week from
/// `zad_view_kid_home`, with add and delete through `zad_set_school_slot` and
/// `zad_delete_school_slot`. The server decides who may; this only asks.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/components/zad_field_dialog.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/family/application/family_life_controller.dart';
import 'package:zad/shared/family/domain/family_life.dart';

/// The timetable of the child [memberId] (a `family_members.id`).
class SchoolTimetableEditor extends ConsumerStatefulWidget {
  /// Creates the editor.
  const new({required this.memberId, super.key});

  /// The child's `family_members.id`.
  final String memberId;

  @override
  ConsumerState<SchoolTimetableEditor> createState() => _EditorState();
}

class _EditorState extends ConsumerState<SchoolTimetableEditor> {
  List<SchoolSlot>? _slots;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final home = await ref
          .read(familyLifeRemoteProvider)
          .fetchKidHome(memberId: widget.memberId)
          .timeout(kScreenReadTimeout);
      final week = home['timetable_week'] as List<dynamic>? ?? const [];
      if (!mounted) return;
      setState(() {
        _failed = false;
        _slots = <SchoolSlot>[
          for (final s in week)
            SchoolSlot.fromJson(Map<String, dynamic>.from(s as Map)),
        ];
      });
    } on Object {
      if (mounted) setState(() => _failed = true);
    }
  }

  void _retry() {
    setState(() => _failed = false);
    unawaited(_load());
  }

  Future<void> _run(Future<void> Function() call) async {
    try {
      await call();
      await _load();
    } on Object {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(
        context,
      )?.showSnackBar(SnackBar(content: Text(context.l10n.schoolSlotFailed)));
    }
  }

  Future<void> _add() async {
    final l10n = context.l10n;
    var weekday = 1;
    var start = const TimeOfDay(hour: 8, minute: 0);
    var end = const TimeOfDay(hour: 8, minute: 45);
    final locale = Localizations.localeOf(context).toString();
    final picked = await showFieldDialog<List<String>>(
      context: context,
      initial: const <String>['', ''],
      builder: (ctx, fields) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(l10n.schoolTimetableAdd),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                DropdownButtonFormField<int>(
                  initialValue: weekday,
                  decoration: InputDecoration(labelText: l10n.schoolDayLabel),
                  items: <DropdownMenuItem<int>>[
                    for (var d = 1; d <= 7; d++)
                      DropdownMenuItem<int>(
                        value: d,
                        child: Text(_dayName(d, locale)),
                      ),
                  ],
                  onChanged: (v) => setLocal(() => weekday = v ?? weekday),
                ),
                const SizedBox(height: ZadSpacing.sm),
                Row(
                  children: <Widget>[
                    for (final isStart in <bool>[true, false])
                      Expanded(
                        child: TextButton(
                          style: TextButton.styleFrom(
                            minimumSize: const Size(44, 44),
                          ),
                          onPressed: () async {
                            final t = await showTimePicker(
                              context: ctx,
                              initialTime: isStart ? start : end,
                            );
                            if (t == null) return;
                            setLocal(() => isStart ? start = t : end = t);
                          },
                          child: Text(_hhmm(isStart ? start : end)),
                        ),
                      ),
                  ],
                ),
                TextField(
                  controller: fields[0],
                  maxLength: 60,
                  decoration: InputDecoration(
                    labelText: l10n.schoolSubjectLabel,
                  ),
                ),
                TextField(
                  controller: fields[1],
                  maxLength: 40,
                  decoration: InputDecoration(labelText: l10n.schoolRoomLabel),
                ),
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(l10n.commonCancel),
            ),
            FilledButton(
              onPressed: () {
                if (fields[0].text.trim().isEmpty) return;
                if (_mins(end) <= _mins(start)) return;
                Navigator.of(ctx).pop(<String>[fields[0].text, fields[1].text]);
              },
              child: Text(l10n.commonSave),
            ),
          ],
        ),
      ),
    );
    if (picked == null) return;
    await _run(
      () => ref
          .read(familyLifeRemoteProvider)
          .setSchoolSlot(
            memberId: widget.memberId,
            weekday: weekday,
            startsAt: _hhmm(start),
            endsAt: _hhmm(end),
            subject: picked[0].trim(),
            room: picked[1].trim().isEmpty ? null : picked[1].trim(),
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final locale = Localizations.localeOf(context).toString();
    final slots = _slots;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            const Icon(ZadIcons.timetable, size: 18),
            const SizedBox(width: 6),
            Expanded(
              child: Text(l10n.schoolTimetableTitle, style: ZadType.titleSmall),
            ),
            IconButton(
              tooltip: l10n.schoolTimetableAdd,
              constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
              onPressed: slots == null ? null : () => unawaited(_add()),
              icon: const Icon(Icons.add),
            ),
          ],
        ),
        if (_failed) ...<Widget>[
          Text(
            l10n.schoolLoadFailed,
            style: ZadType.bodyMedium.copyWith(color: ZadColors.inkMuted),
          ),
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
            onPressed: _retry,
            child: Text(l10n.commonRetry),
          ),
        ]
        else if (slots == null)
          const LinearProgressIndicator()
        else if (slots.isEmpty)
          Text(
            l10n.schoolTimetableEmpty,
            style: ZadType.bodyMedium.copyWith(color: ZadColors.inkMuted),
          )
        else
          for (final s in slots)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(s.subject),
              subtitle: Text(
                '${_dayName(s.weekday, locale)} · ${s.startsAt}–${s.endsAt}'
                '${s.room == null ? '' : ' · ${s.room}'}',
              ),
              trailing: IconButton(
                tooltip: l10n.commonDelete,
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                icon: const Icon(Icons.delete_outline),
                onPressed: () => _run(
                  () =>
                      ref.read(familyLifeRemoteProvider).deleteSchoolSlot(s.id),
                ),
              ),
            ),
      ],
    );
  }
}

// 2024-01-01 is a Monday, so day N of January 2024 is ISO weekday N.
String _dayName(int isoWeekday, String locale) =>
    DateFormat.EEEE(locale).format(DateTime(2024, 1, isoWeekday));

String _hhmm(TimeOfDay t) {
  final h = t.hour.toString().padLeft(2, '0');
  final m = t.minute.toString().padLeft(2, '0');
  return '$h:$m';
}

int _mins(TimeOfDay t) => t.hour * 60 + t.minute;
