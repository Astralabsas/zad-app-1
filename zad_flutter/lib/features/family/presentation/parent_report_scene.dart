/// The parent's weekly report scene (E8.1): Zado at the top of the report
/// section, saying in one line where the reports are. Drawn inside
/// [ZadScene], like the scan scene it follows.
///
/// Three states: [ParentReportPhase.waiting] while the reports load,
/// [ParentReportPhase.empty] when none was written yet (the job is weekly),
/// [ParentReportPhase.ready] once they are in.
/// Ad point (E13): none, on purpose (a family report).
library;

import 'package:flutter/material.dart';
import 'package:zad/core/design/components/zad_scene.dart';
import 'package:zad/core/design/components/zad_shop_motion.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/orb/domain/companion_state.dart';
import 'package:zad/shared/orb/presentation/companion_orb.dart';

/// Where the scene is.
enum ParentReportPhase {
  /// The reports are loading.
  waiting,

  /// No report exists yet.
  empty,

  /// At least one report is in.
  ready,
}

/// Zado and one line about the reports.
class ParentReportScene extends StatelessWidget {
  /// Creates the scene.
  const new({required this.phase, super.key});

  /// The state to draw.
  final ParentReportPhase phase;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final line = switch (phase) {
      ParentReportPhase.waiting => l.parentReportSceneWaiting,
      ParentReportPhase.empty => l.parentReportSceneEmpty,
      ParentReportPhase.ready => l.parentReportSceneReady,
    };
    final mood = switch (phase) {
      ParentReportPhase.waiting => CompanionState.focused,
      ParentReportPhase.empty => CompanionState.idle,
      ParentReportPhase.ready => CompanionState.happy,
    };
    return ZadScene(
      child: Padding(
        padding: const EdgeInsets.only(bottom: ZadSpacing.sm),
        child: Row(
          key: ValueKey<String>('parent-report-scene-${phase.name}'),
          children: <Widget>[
            CompanionOrb(
              state: mood,
              size: 64,
              animated: !MediaQuery.disableAnimationsOf(context),
            ),
            const SizedBox(width: ZadSpacing.md),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      line,
                      style: ZadType.bodyMedium.copyWith(
                        color: ZadColors.slate,
                      ),
                    ),
                  ),
                  if (phase == ParentReportPhase.waiting) ...const <Widget>[
                    SizedBox(height: ZadSpacing.sm),
                    ClipRRect(
                      borderRadius: BorderRadius.all(Radius.circular(4)),
                      child: SizedBox(
                        width: 120,
                        height: 8,
                        child: ZadShimmer(),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
