/// The entry dialogs of «السكر والأنسولين». Every number is the patient's
/// own: no field is ever filled with an insulin amount.
library;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:zad/core/design/components/zad_field_dialog.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/glucose/domain/glucose.dart';

/// «قبل الأكل» and the others.
String readingContextName(ZadL10n l, String context) => switch (context) {
  'fasting' => l.glCtxFasting,
  'before_meal' => l.glCtxBeforeMeal,
  'after_meal' => l.glCtxAfterMeal,
  'bedtime' => l.glCtxBedtime,
  _ => l.glCtxOther,
};

/// An injection site's name.
String siteName(ZadL10n l, String site) => switch (site) {
  'abdomen_left' => l.glSiteAbdomenLeft,
  'abdomen_right' => l.glSiteAbdomenRight,
  'thigh_left' => l.glSiteThighLeft,
  'thigh_right' => l.glSiteThighRight,
  'arm_left' => l.glSiteArmLeft,
  'arm_right' => l.glSiteArmRight,
  'buttock_left' => l.glSiteButtockLeft,
  _ => l.glSiteButtockRight,
};

/// «قبل الأكل» or «طويل المفعول».
String insulinKindName(ZadL10n l, InsulinKind kind) =>
    kind == InsulinKind.meal ? l.glKindMeal : l.glKindLong;

/// A yes/no question; true only on the yes button.
Future<bool> askGlucose(BuildContext context, String question) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(question),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.l10n.glNo),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.l10n.glYes),
          ),
        ],
      ),
    ) ??
    false;

/// A date and time chooser as one button.
class WhenButton extends StatelessWidget {
  /// Creates it.
  const new({required this.at, required this.onChanged, super.key});

  /// The chosen moment (device clock, shown as such).
  final DateTime at;

  /// A new choice.
  final ValueChanged<DateTime> onChanged;

  Future<void> _pick(BuildContext context) async {
    final day = await showDatePicker(
      context: context,
      initialDate: at,
      firstDate: DateTime.now().subtract(const Duration(days: 31)),
      lastDate: DateTime.now(),
    );
    if (day == null || !context.mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(at),
    );
    if (time == null) return;
    var chosen = DateTime(day.year, day.month, day.day, time.hour, time.minute);
    if (chosen.isAfter(DateTime.now())) chosen = DateTime.now();
    onChanged(chosen);
  }

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    onPressed: () => _pick(context),
    icon: const Icon(Icons.schedule),
    label: Text(DateFormat('d/M  HH:mm', context.dateLocale).format(at)),
  );
}

/// What the reading dialog came to.
typedef ReadingEntry = ({double value, DateTime at, String context});

/// Asks for a reading. With [initialValue] (a photo read) the patient must
/// confirm value, unit and time; nothing is saved by the read itself.
Future<ReadingEntry?> showReadingDialog(
  BuildContext context, {
  required GlucoseUnit unit,
  double? initialValue,
  DateTime? initialAt,
}) => showFieldDialog<ReadingEntry>(
  context: context,
  initial: <String>[
    if (initialValue == null) '' else formatHealthNumber(initialValue),
  ],
  builder: (context, fields) => _ReadingDialog(
    unit: unit,
    fromPhoto: initialValue != null,
    field: fields.first,
    at: initialAt ?? DateTime.now(),
  ),
);

class _ReadingDialog extends StatefulWidget {
  const new({
    required this.unit,
    required this.fromPhoto,
    required this.field,
    required this.at,
  });

  final GlucoseUnit unit;
  final bool fromPhoto;
  final TextEditingController field;
  final DateTime at;

  @override
  State<_ReadingDialog> createState() => _ReadingDialogState();
}

class _ReadingDialogState extends State<_ReadingDialog> {
  late DateTime _at = widget.at;
  String _context = 'other';
  String? _error;

  Future<void> _save() async {
    final l = context.l10n;
    final value = parseHealthNumber(widget.field.text);
    if (value == null || !isStorableGlucose(value, widget.unit)) {
      setState(() => _error = l.glValueInvalid);
      return;
    }
    if (isUnusualGlucose(value, widget.unit) &&
        !await askGlucose(
          context,
          l.glUnusual(formatHealthNumber(value), widget.unit.label),
        )) {
      return;
    }
    if (!mounted) return;
    Navigator.pop<ReadingEntry>(context, (
      value: value,
      at: _at,
      context: _context,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return AlertDialog(
      scrollable: true,
      title: Text(widget.fromPhoto ? l.glConfirmPhotoTitle : l.glAddReading),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (widget.fromPhoto) ...<Widget>[
            Text(l.glConfirmPhotoBody),
            const SizedBox(height: ZadSpacing.md),
          ],
          TextField(
            controller: widget.field,
            autofocus: !widget.fromPhoto,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: l.glValue,
              suffixText: widget.unit.label,
              errorText: _error,
            ),
          ),
          const SizedBox(height: ZadSpacing.md),
          WhenButton(at: _at, onChanged: (v) => setState(() => _at = v)),
          const SizedBox(height: ZadSpacing.md),
          Wrap(
            spacing: ZadSpacing.sm,
            children: <Widget>[
              for (final c in const <String>[
                'fasting',
                'before_meal',
                'after_meal',
                'bedtime',
                'other',
              ])
                ChoiceChip(
                  label: Text(readingContextName(l, c)),
                  selected: _context == c,
                  onSelected: (_) => setState(() => _context = c),
                ),
            ],
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l.glCancel),
        ),
        FilledButton(
          onPressed: _save,
          child: Text(widget.fromPhoto ? l.glConfirmSave : l.glSave),
        ),
      ],
    );
  }
}

/// What the dose dialog came to.
typedef DoseEntry = ({
  InsulinKind kind,
  double units,
  DateTime at,
  String? regimenId,
  String? site,
  bool confirmedDuplicate,
});

/// Asks for an injection: which insulin, the units actually taken, when and
/// where. A second dose soon after another is asked about first.
Future<DoseEntry?> showDoseDialog(
  BuildContext context, {
  required GlucoseData data,
}) => showFieldDialog<DoseEntry>(
  context: context,
  initial: const <String>[''],
  builder: (context, fields) => _DoseDialog(data: data, units: fields.first),
);

class _DoseDialog extends StatefulWidget {
  const new({required this.data, required this.units});

  final GlucoseData data;
  final TextEditingController units;

  @override
  State<_DoseDialog> createState() => _DoseDialogState();
}

class _DoseDialogState extends State<_DoseDialog> {
  late InsulinRegimen? _regimen = widget.data.regimens.firstOrNull;
  late InsulinKind _kind = _regimen?.kind ?? InsulinKind.meal;
  DateTime _at = DateTime.now();
  String? _site;
  String? _error;

  Future<void> _save() async {
    final l = context.l10n;
    final units = parseHealthNumber(widget.units.text);
    if (units == null || units > 300) {
      setState(() => _error = l.glUnitsInvalid);
      return;
    }
    final minutes = duplicateDoseMinutes(widget.data.doses, _kind, _at);
    if (minutes != null && !await askGlucose(context, l.glDuplicate(minutes))) {
      return;
    }
    if (!mounted) return;
    Navigator.pop<DoseEntry>(context, (
      kind: _kind,
      units: units,
      at: _at,
      regimenId: _regimen?.id,
      site: _site,
      confirmedDuplicate: minutes != null,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final last = widget.data.doses.where((d) => d.site != null).firstOrNull;
    return AlertDialog(
      scrollable: true,
      title: Text(l.glAddDose),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Wrap(
            spacing: ZadSpacing.sm,
            children: <Widget>[
              if (widget.data.regimens.isEmpty)
                for (final k in InsulinKind.values)
                  ChoiceChip(
                    label: Text(insulinKindName(l, k)),
                    selected: _kind == k,
                    onSelected: (_) => setState(() => _kind = k),
                  )
              else
                for (final r in widget.data.regimens)
                  ChoiceChip(
                    label: Text('${r.name} (${insulinKindName(l, r.kind)})'),
                    selected: _regimen?.id == r.id,
                    onSelected: (_) => setState(() {
                      _regimen = r;
                      _kind = r.kind;
                    }),
                  ),
            ],
          ),
          const SizedBox(height: ZadSpacing.md),
          TextField(
            controller: widget.units,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: l.glUnitsTaken,
              errorText: _error,
            ),
          ),
          const SizedBox(height: ZadSpacing.md),
          WhenButton(at: _at, onChanged: (v) => setState(() => _at = v)),
          const SizedBox(height: ZadSpacing.md),
          Text(l.glSite),
          Wrap(
            spacing: ZadSpacing.sm,
            children: <Widget>[
              for (final s in kInjectionSites)
                ChoiceChip(
                  label: Text(siteName(l, s)),
                  selected: _site == s,
                  onSelected: (on) => setState(() => _site = on ? s : null),
                ),
            ],
          ),
          if (last != null) Text(l.glLastSite(siteName(l, last.site!))),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l.glCancel),
        ),
        FilledButton(onPressed: _save, child: Text(l.glSave)),
      ],
    );
  }
}
