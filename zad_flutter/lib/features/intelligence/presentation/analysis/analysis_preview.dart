/// «تحليل زاد» on the brain's own page: the month's figure, its days as small
/// bars, the other areas and the first finding. A tap opens the analysis;
/// without an answer it is a plain door.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/intelligence/application/analysis_provider.dart';
import 'package:zad/features/intelligence/domain/analysis_view.dart';
import 'package:zad/features/intelligence/presentation/analysis/analysis_findings.dart';
import 'package:zad/features/intelligence/presentation/analysis/analysis_format.dart';
import 'package:zad/features/intelligence/presentation/analysis/analysis_rows.dart';
import 'package:zad/features/intelligence/presentation/intelligence_screen.dart';
import 'package:zad/shared/market/application/shown_currency.dart';
import 'package:zad/shared/worlds/world_card.dart';

/// The card.
class AnalysisPreviewCard extends ConsumerWidget {
  /// Creates it.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final view = ref.watch(analysisProvider(30)).value;
    final shown = view != null && view.totals.txns > 0;
    return ZadWorldCard(
      onTap: () => unawaited(showIntelligenceScreen(context)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  l.brainCardAnalysisTitle,
                  style: ZadType.titleMedium.copyWith(
                    color: ZadWorldColors.darkInk,
                  ),
                ),
              ),
              const Icon(
                ZadIcons.forward,
                size: 18,
                color: ZadWorldColors.darkInkMuted,
              ),
            ],
          ),
          const SizedBox(height: ZadSpacing.xs),
          if (shown)
            _Month(view: view, currency: ref.watch(shownCurrencyProvider))
          else
            Text(
              l.brainCardAnalysisBody,
              style: ZadType.bodySmall.copyWith(
                color: ZadWorldColors.darkInkMuted,
              ),
            ),
        ],
      ),
    );
  }
}

class _Month extends StatelessWidget {
  const new({required this.view, required this.currency});

  final AnalysisView view;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final t = view.totals;
    final found = view.findings.firstOrNull;
    final muted = ZadType.bodySmall.copyWith(
      color: ZadWorldColors.darkInkMuted,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: ZadSpacing.md,
          runSpacing: ZadSpacing.xs,
          children: <Widget>[
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(l.anCaptionMonth, style: muted),
                Text.rich(
                  TextSpan(
                    text: figure(t.spent),
                    style: ZadType.figure(30)
                        .copyWith(color: ZadWorldColors.darkInk),
                    children: <InlineSpan>[
                      TextSpan(text: ' $currency', style: muted),
                    ],
                  ),
                ),
              ],
            ),
            if (t.changePct case final change? when change != 0)
              AnalysisChangePill(change: change),
          ],
        ),
        const SizedBox(height: ZadSpacing.md),
        ExcludeSemantics(
          child: CustomPaint(
            size: const Size.fromHeight(52),
            painter: _Bars(view.points),
          ),
        ),
        const SizedBox(height: ZadSpacing.md),
        Wrap(
          spacing: ZadSpacing.lg,
          runSpacing: ZadSpacing.xs,
          children: <Widget>[
            for (final (area, value) in <(AnalysisArea, String?)>[
              (AnalysisArea.house, t.items > 0 ? l.anItems(t.items) : null),
              (
                AnalysisArea.health,
                t.due > 0 ? l.anDosesOfTotal(t.taken, t.due) : null,
              ),
              (AnalysisArea.family, t.visits > 0 ? l.anVisits(t.visits) : null),
              (AnalysisArea.zad, t.zad > 0 ? l.anActs(t.zad) : null),
            ])
              if (value != null)
                Text.rich(
                  TextSpan(
                    children: <InlineSpan>[
                      WidgetSpan(
                        alignment: PlaceholderAlignment.middle,
                        child: Icon(
                          Icons.circle,
                          size: 9,
                          color: areaColor(area),
                        ),
                      ),
                      TextSpan(text: '  ${areaName(l, area)}: $value'),
                    ],
                  ),
                  style: muted,
                ),
          ],
        ),
        if (found != null) ...<Widget>[
          const SizedBox(height: ZadSpacing.md),
          DecoratedBox(
            decoration: BoxDecoration(
              color: ZadWorldColors.darkRaised,
              borderRadius: BorderRadius.circular(ZadRadii.chip),
            ),
            child: Padding(
              padding: const EdgeInsets.all(ZadSpacing.md),
              child: Row(
                children: <Widget>[
                  const Icon(
                    ZadIcons.assistant,
                    size: 18,
                    color: ZadWorldColors.darkGlow,
                  ),
                  const SizedBox(width: ZadSpacing.sm),
                  Expanded(
                    child: Text(
                      findingText(l, found, currency).title,
                      style: ZadType.titleSmall.copyWith(
                        color: ZadWorldColors.darkInk,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// The days as bars, the earlier on the left like the page's own plot.
class _Bars extends CustomPainter {
  const new(this.points);

  final List<AnalysisPoint> points;

  @override
  void paint(Canvas canvas, Size size) {
    final most = points.fold<double>(1, (m, p) => math.max(m, p.spent * 1.0));
    final step = size.width / points.length;
    final spent = Paint()..color = ZadWorldColors.areaMoney;
    final none = Paint()..color = ZadWorldColors.darkOutline;
    for (final (i, p) in points.indexed) {
      final h = p.spent > 0 ? math.max(4, p.spent / most * size.height) : 2;
      canvas.drawRRect(
        RRect.fromLTRBAndCorners(
          i * step + 1,
          size.height - h,
          (i + 1) * step - 1,
          size.height,
          topLeft: const Radius.circular(3),
          topRight: const Radius.circular(3),
        ),
        p.spent > 0 ? spent : none,
      );
    }
  }

  @override
  bool shouldRepaint(_Bars old) => old.points != points;
}
