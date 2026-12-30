/// «التقارير»: the four longer reads, each on its own page.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/components/zad_icon_chip.dart';
import 'package:zad/core/design/components/zad_pressable.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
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
    final rows = <(IconData, String, String, Future<void> Function())>[
      (
        Icons.picture_as_pdf_outlined,
        l.anReportMonthly,
        l.anReportMonthlyBody,
        () => showBrainReport(context, ref),
      ),
      (
        Icons.date_range,
        l.anReportPeriod,
        l.anReportPeriodBody,
        () => showPeriodReport(context),
      ),
      (
        Icons.money_off,
        l.anReportStress,
        l.anReportStressBody,
        () => showStressTest(context),
      ),
      (
        ZadIcons.assistant,
        l.anReportAi,
        l.anReportAiBody,
        () => showAiReport(context),
      ),
    ];
    return ZadWorldCard(
      child: Column(
        children: <Widget>[
          for (final (icon, title, body, open) in rows)
            ZadPressable(
              onPressed: () => unawaited(open()),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 60),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: ZadSpacing.sm),
                  child: Row(
                    children: <Widget>[
                      ZadIconChip(
                        icon: icon,
                        tint: ZadWorldColors.darkGlow,
                        size: 40,
                      ),
                      const SizedBox(width: ZadSpacing.md),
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
        ],
      ),
    );
  }
}
