/// What the next finding still needs: how much is there, and the door to the
/// place that adds more.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/intelligence/domain/analysis_view.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/worlds/world_card.dart';
import 'package:zad/shared/worlds/zad_world.dart';

/// A need in words.
({String title, String why}) needText(ZadL10n l, AnalysisNeed need) {
  final left = need.need - need.have;
  return switch (need.id) {
    NeedId.expenses => (
      title: l.anNeedExpenses(l.anDays(left)),
      why: l.anNeedExpensesWhy,
    ),
    NeedId.receipts => (
      title: l.anNeedReceipts(l.anReceipts(left)),
      why: l.anNeedReceiptsWhy,
    ),
    NeedId.doses => (
      title: l.anNeedDoses(l.anDays(left)),
      why: l.anNeedDosesWhy,
    ),
    NeedId.labels => (
      title: l.anNeedLabels(l.anExpenses(left)),
      why: l.anNeedLabelsWhy,
    ),
  };
}

void _open(BuildContext context, NeedId id) {
  Future<void>? world(ZadWorld w) => ZadScreens.worldScreen(w)?.call(context);
  final opened = switch (id) {
    NeedId.expenses => ZadScreens.showQuickExpenseSheet(context),
    NeedId.receipts => ZadScreens.openZadCamera(context),
    NeedId.doses => world(ZadWorld.ph),
    NeedId.labels => world(ZadWorld.tx),
  };
  if (opened != null) unawaited(opened);
}

/// The card: the three closest to done.
class AnalysisNeeds extends StatelessWidget {
  /// Creates it.
  const new({required this.needs, super.key});

  /// Closest to done first.
  final List<AnalysisNeed> needs;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return ZadWorldCard(
      child: Column(
        children: <Widget>[
          for (final need in needs.take(3))
            Semantics(
              button: true,
              child: InkWell(
                onTap: () => _open(context, need.id),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: ZadSpacing.sm),
                  child: Row(
                    children: <Widget>[
                      SizedBox.square(
                        dimension: 48,
                        child: Stack(
                          fit: StackFit.expand,
                          children: <Widget>[
                            CircularProgressIndicator(
                              value: need.have / need.need,
                              strokeWidth: 4,
                              color: ZadWorldColors.darkGlow,
                              backgroundColor: ZadWorldColors.darkOutline,
                            ),
                            Center(
                              child: Text(
                                '${need.have}/${need.need}',
                                textDirection: TextDirection.ltr,
                                textScaler: TextScaler.noScaling,
                                style: ZadType.labelMedium.copyWith(
                                  color: ZadWorldColors.darkInk,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: ZadSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              needText(l, need).title,
                              style: ZadType.titleSmall.copyWith(
                                color: ZadWorldColors.darkInk,
                              ),
                            ),
                            Text(
                              needText(l, need).why,
                              style: ZadType.bodySmall.copyWith(
                                color: ZadWorldColors.darkInkMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right,
                        color: ZadWorldColors.darkInkMuted,
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
