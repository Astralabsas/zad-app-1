/// What the patient sees when a reading crosses their own limit: calm, the
/// number, their doctor's words as written, a call, and «قيس تاني». No
/// advice of Zad's own about insulin or food.
library;

import 'package:flutter/material.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/glucose/presentation/glucose_call.dart';
import 'package:zad/shared/glucose/domain/glucose.dart';

/// Pops true for «قيس تاني».
class GlucoseDangerScreen extends StatelessWidget {
  /// Creates it.
  const new({
    required this.reading,
    required this.danger,
    required this.settings,
    super.key,
  });

  /// The reading that crossed the limit.
  final GlucoseReading reading;

  /// Which side.
  final GlucoseDanger danger;

  /// The patient's instructions and numbers.
  final GlucoseSettings settings;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final instructions = settings.doctorInstructions;
    return Scaffold(
      appBar: AppBar(title: Text(l.glTitle)),
      body: ListView(
        padding: const EdgeInsets.all(ZadSpacing.gutter),
        children: <Widget>[
          Text(
            danger == GlucoseDanger.low ? l.glPastLow : l.glPastHigh,
            style: ZadType.titleSmall,
          ),
          const SizedBox(height: ZadSpacing.md),
          Text(
            reading.shown,
            textDirection: TextDirection.ltr,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.displaySmall,
          ),
          const SizedBox(height: ZadSpacing.lg),
          if (instructions != null) ...<Widget>[
            Text(l.glDoctorSays, style: ZadType.titleSmall),
            const SizedBox(height: ZadSpacing.sm),
            Text(instructions),
            const SizedBox(height: ZadSpacing.lg),
          ],
          CallButton(label: l.glCallDoctor, phone: settings.doctorPhone),
          CallButton(label: l.glCallEmergency, phone: settings.emergencyPhone),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
            onPressed: () => Navigator.pop(context, true),
            child: Text(l.glMeasureAgain),
          ),
          const SizedBox(height: ZadSpacing.lg),
          Text(
            '${l.glAlertNeedsInternet}\n${l.glNotMedical}',
            style: ZadType.labelSmall.copyWith(color: ZadColors.inkMuted),
          ),
        ],
      ),
    );
  }
}
