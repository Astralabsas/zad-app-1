/// «التقارير»: the four longer reads, each on its own page.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/intelligence/presentation/ai_report_screen.dart';
import 'package:zad/features/intelligence/presentation/export_report_button.dart';
import 'package:zad/features/intelligence/presentation/period_report_screen.dart';
import 'package:zad/features/intelligence/presentation/stress_test_screen.dart';
import 'package:zad/shared/worlds/world_card.dart';

/// The card.
class AnalysisReports extends ConsumerWidget {
  /// Creates it.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final rows = <(String, String, Future<void> Function())>[
      (
        l.anReportMonthly,
        l.anReportMonthlyBody,
        () => showBrainReport(context, ref),
      ),
      (l.anReportPeriod, l.anReportPeriodBody, () => showPeriodReport(context)),
      (l.anReportStress, l.anReportStressBody, () => showStressTest(context)),
      (l.anReportAi, l.anReportAiBody, () => showAiReport(context)),
    ];
    return ZadWorldCard(
      child: Column(
        children: <Widget>[
          for (final (title, body, open) in rows)
            Semantics(
              button: true,
              child: InkWell(
                onTap: () => unawaited(open()),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 60),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: ZadSpacing.sm,
                    ),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                title,
                                style: ZadType.titleSmall.copyWith(
                                  color: ZadWorldColors.darkInk,
                                ),
                              ),
                              Text(
                                body,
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
            ),
        ],
      ),
    );
  }
}
