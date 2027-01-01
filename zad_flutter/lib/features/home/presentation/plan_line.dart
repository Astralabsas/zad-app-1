/// One line of «خطة البيت» with a short label for how it stands. The server
/// says the state and the alternative; this only shows them. No state, no
/// label.
library;

import 'package:flutter/material.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/home/data/home_plan_remote.dart';

/// A plan line; the text is the server's Arabic whatever the app's language.
class PlanLine extends StatelessWidget {
  /// Creates the line.
  const new(this.text, this.state, {super.key});

  /// The line as the server worded it.
  final String text;

  /// How it stands; null shows today's plain line.
  final PlanLineState? state;

  @override
  Widget build(BuildContext context) {
    final line = Text(
      text,
      textDirection: TextDirection.rtl,
      style: ZadType.bodyMedium,
    );
    final l = context.l10n;
    // «open» has no label; waiting is never shown as «not done».
    final cue = switch (state?.state) {
      'done' => (l.homePlanStateDone, Icons.check_circle_outline),
      'waiting' => (l.homePlanStateWaiting, Icons.schedule),
      'not_yet' => (l.homePlanStateNotYet, Icons.hourglass_empty),
      'partial' => (l.homePlanStatePartial, Icons.timelapse),
      'cant' => (l.homePlanStateCant, Icons.highlight_off),
      _ => null,
    };
    if (cue == null) return line;
    final quiet = ZadType.labelSmall.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        line,
        Row(
          children: <Widget>[
            Icon(cue.$2, size: 14, color: quiet.color),
            const SizedBox(width: ZadSpacing.xs),
            Text(cue.$1, style: quiet),
            if (state?.alt case final alt?) ...<Widget>[
              const SizedBox(width: ZadSpacing.xs),
              Flexible(
                child: Text(
                  alt,
                  textDirection: TextDirection.rtl,
                  style: quiet,
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}
