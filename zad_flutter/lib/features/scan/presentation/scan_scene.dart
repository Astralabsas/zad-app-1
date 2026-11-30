/// The receipt scan scene (E7): Zado at the top of the scan sheet, saying in
/// one line what is happening with the paper. Drawn inside [ZadScene], so it
/// enters like every other scene.
///
/// Three states: [ScanPhase.waiting] while the AI reads the receipt,
/// [ScanPhase.empty] when nothing could be read, [ScanPhase.result] once it
/// was read. Ad point (E13): none is drawn here. The wait ad
/// (`ZadAiWaitAd`) and the break after a saved scan (`scanSaved`) already
/// exist on the sheet; kids mode and the pacer gate both.
library;

import 'package:flutter/material.dart';
import 'package:zad/core/design/components/zad_scene.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/orb/domain/companion_state.dart';
import 'package:zad/shared/orb/presentation/companion_orb.dart';

/// Where the scene is.
enum ScanPhase {
  /// The receipt is being read.
  waiting,

  /// The receipt could not be read.
  empty,

  /// The receipt was read.
  result,
}

/// Zado and one line about the receipt.
class ScanScene extends StatelessWidget {
  /// Creates the scene.
  const new({required this.phase, super.key});

  /// The state to draw.
  final ScanPhase phase;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final line = switch (phase) {
      ScanPhase.waiting => l.scanSceneWaiting,
      ScanPhase.empty => l.scanSceneEmpty,
      ScanPhase.result => l.scanSceneResult,
    };
    final mood = switch (phase) {
      ScanPhase.waiting => CompanionState.focused,
      ScanPhase.empty => CompanionState.idle,
      ScanPhase.result => CompanionState.happy,
    };
    return ZadScene(
      child: Padding(
        padding: const EdgeInsets.only(bottom: ZadSpacing.sm),
        child: Row(
          key: ValueKey<String>('scan-scene-${phase.name}'),
          children: <Widget>[
            CompanionOrb(state: mood, size: 64),
            const SizedBox(width: ZadSpacing.md),
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Text(
                  line,
                  style: ZadType.bodyMedium.copyWith(color: ZadColors.slate),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
