/// The add and edit dialog of one entry.
library;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:zad/core/design/components/zad_field_dialog.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/private_space/domain/private_entry.dart';

/// A symptom's name.
String symptomName(ZadL10n l, String code) => switch (code) {
  'cramps' => l.psSymCramps,
  'headache' => l.psSymHeadache,
  'back_pain' => l.psSymBack,
  'fatigue' => l.psSymFatigue,
  'mood' => l.psSymMood,
  'bloating' => l.psSymBloating,
  'nausea' => l.psSymNausea,
  'dizziness' => l.psSymDizzy,
  _ => l.psSymHeavy,
};

/// The entry as filled in, or null when cancelled or left empty.
Future<PrivateEntry?> showPrivateEntryDialog(
  BuildContext context, {
  required PrivateKind kind,
  required String id,
  required DateTime today,
  PrivateEntry? old,
}) {
  var day = old?.day ?? today;
  var end = old?.end;
  var severe = old?.severe ?? false;
  final symptoms = <String>{...?old?.symptoms};
  return showFieldDialog<PrivateEntry>(
    context: context,
    initial: <String>[old?.text ?? '', old?.amount?.toString() ?? ''],
    builder: (context, fields) => StatefulBuilder(
      builder: (context, setState) {
        final l = context.l10n;
        final cycle = kind == PrivateKind.cycle;

        Future<DateTime?> pick(DateTime initial, DateTime first) async {
          final d = await showDatePicker(
            context: context,
            initialDate: DateTime(initial.year, initial.month, initial.day),
            firstDate: DateTime(first.year, first.month, first.day),
            lastDate: DateTime(today.year, today.month, today.day),
          );
          return d == null ? null : DateTime.utc(d.year, d.month, d.day);
        }

        String date(DateTime d) =>
            DateFormat.yMMMd(context.dateLocale).format(d);

        void save() {
          final text = fields[0].text.trim();
          final amount = double.tryParse(fields[1].text.trim());
          if (!cycle && text.isEmpty) return;
          if (kind == PrivateKind.expense && amount == null) return;
          Navigator.of(context).pop(
            PrivateEntry(
              id: id,
              kind: kind,
              text: text,
              amount: kind == PrivateKind.expense ? amount : null,
              day: day,
              end: cycle && end != null && !end!.isBefore(day) ? end : null,
              symptoms: cycle ? symptoms.toList() : const <String>[],
              severe: cycle && severe,
            ),
          );
        }

        final earliest = DateTime.utc(today.year - 3);
        return AlertDialog(
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                TextField(
                  key: const Key('psText'),
                  controller: fields[0],
                  maxLength: 2000,
                  minLines: 1,
                  maxLines: 4,
                  // Nothing typed here teaches the keyboard.
                  enableSuggestions: false,
                  autocorrect: false,
                  enableIMEPersonalizedLearning: false,
                  decoration: InputDecoration(
                    counterText: '',
                    labelText: switch (kind) {
                      PrivateKind.item => l.psItemName,
                      PrivateKind.expense => l.psExpenseWhat,
                      _ => l.psNote,
                    },
                  ),
                ),
                if (kind == PrivateKind.expense)
                  TextField(
                    key: const Key('psAmount'),
                    controller: fields[1],
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    enableIMEPersonalizedLearning: false,
                    decoration: InputDecoration(labelText: l.psAmount),
                  ),
                const SizedBox(height: ZadSpacing.sm),
                TextButton(
                  onPressed: () async {
                    final d = await pick(day, earliest);
                    if (d != null) setState(() => day = d);
                  },
                  child: Text(cycle ? l.psPeriodStart(date(day)) : date(day)),
                ),
                if (cycle) ...<Widget>[
                  TextButton(
                    onPressed: () async {
                      final from = day;
                      final d = await pick(
                        end == null || end!.isBefore(from) ? today : end!,
                        from,
                      );
                      if (d != null) setState(() => end = d);
                    },
                    child: Text(
                      end == null
                          ? l.psPeriodEndOpen
                          : l.psPeriodEnd(date(end!)),
                    ),
                  ),
                  Wrap(
                    spacing: ZadSpacing.sm,
                    children: <Widget>[
                      for (final code in kCycleSymptoms)
                        FilterChip(
                          label: Text(symptomName(l, code)),
                          selected: symptoms.contains(code),
                          onSelected: (on) => setState(
                            () =>
                                on ? symptoms.add(code) : symptoms.remove(code),
                          ),
                        ),
                    ],
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: severe,
                    onChanged: (v) => setState(() => severe = v ?? false),
                    title: Text(l.psSevere),
                  ),
                  if (severe) Text(l.psSeeDoctor),
                ],
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l.psCancel),
            ),
            FilledButton(onPressed: save, child: Text(l.psSave)),
          ],
        );
      },
    ),
  );
}
