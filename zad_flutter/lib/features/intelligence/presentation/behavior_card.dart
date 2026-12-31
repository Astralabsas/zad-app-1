/// «سلوكك في الصرف»: when in the week the money goes, where it goes most,
/// and what changed since last month. The owner asked for analysis of
/// spending **and behaviour** on عقل زاد (2026-10-01); the charts above it
/// show amounts, this shows habits. From the cached transactions — no model
/// call.
library;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:timezone/timezone.dart' as tz;
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/intelligence/domain/category_shown.dart';
import 'package:zad/features/intelligence/domain/spending_series.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';
import 'package:zad/shared/transactions/domain/transaction.dart';
import 'package:zad/shared/worlds/world_card.dart';
import 'package:zad/shared/worlds/world_tone.dart';

String _money(double v) => NumberFormat('#,##0', 'en').format(v);

/// «القهوة زادت ٤٠٪» / «جديد الشهر ده» / «قلّت ٢٠٪».
String changeLine((String, double, double) c, [ZadL10n? l]) {
  final s10n = l ?? zadL10nArabic;
  final (category, now, before) = c;
  final name = categoryShown(category, s10n);
  if (before <= 0) return s10n.irChangeNew(name, _money(now));
  final pct = ((now - before) / before * 100).round();
  return pct >= 0
      ? s10n.irChangeUp(name, pct, _money(before), _money(now))
      : s10n.irChangeDown(name, -pct, _money(before), _money(now));
}

/// The card.
class BehaviorCard extends ConsumerWidget {
  /// Creates the card for [rows] in [currency].
  const new({required this.rows, required this.currency, super.key});

  /// The cached transactions.
  final List<ZadTransaction> rows;

  /// The account's currency.
  final String currency;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final zone = tz.getLocation(ref.watch(accountTimeZoneProvider));
    DateTime local(DateTime utc) => tz.TZDateTime.from(utc.toUtc(), zone);
    final now = local(ref.read(nowProvider)());
    final today = DateTime.utc(now.year, now.month, now.day);
    final week = weekdayAverages(rows, today: today, local: local);
    final monthAgo = today.subtract(const Duration(days: 29));
    final places = topPlaces(
      rows.where((t) => !local(t.createdAt).isBefore(monthAgo)),
    );
    final changes = categoryChanges(rows, today: today, local: local);
    final peak = week.reduce((a, b) => b.$2 > a.$2 ? b : a);
    final hasWeek = peak.$2 > 0;
    if (!hasWeek && places.isEmpty && changes.isEmpty) {
      return const SizedBox.shrink();
    }

    final tone = ZadWorldTone.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: ZadSpacing.lg),
      child: ZadWorldCard(
        child: DefaultTextStyle.merge(
          style: TextStyle(color: tone.ink),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(context.l10n.irBehaviorTitle, style: ZadType.titleMedium),
              if (hasWeek) ...<Widget>[
                Text(
                  context.l10n
                      .irPeakDay(
                        context.l10n.irWeekdayCasual('d${peak.$1}'),
                        _money(peak.$2),
                        currency,
                      )
                      .trim(),
                  style: ZadType.bodySmall.copyWith(color: tone.inkMuted),
                ),
                const SizedBox(height: ZadSpacing.md),
                SizedBox(
                  height: 120,
                  child: BarChart(
                    BarChartData(
                      gridData: const FlGridData(show: false),
                      borderData: FlBorderData(show: false),
                      barTouchData: const BarTouchData(enabled: false),
                      titlesData: FlTitlesData(
                        leftTitles: const AxisTitles(),
                        rightTitles: const AxisTitles(),
                        topTitles: const AxisTitles(),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            getTitlesWidget: (v, _) => Text(
                              // The list is Saturday first; the string
                              // takes DateTime.weekday (Monday 1).
                              context.l10n.weekdayShort(
                                'd${(v.toInt() + 5) % 7 + 1}',
                              ),
                              style: ZadType.labelSmall,
                            ),
                          ),
                        ),
                      ),
                      barGroups: <BarChartGroupData>[
                        for (var i = 0; i < week.length; i++)
                          BarChartGroupData(
                            x: i,
                            barRods: <BarChartRodData>[
                              BarChartRodData(
                                toY: week[i].$2,
                                width: 14,
                                borderRadius: BorderRadius.circular(4),
                                color: week[i] == peak
                                    ? ZadWorldColors.achievements
                                    : ZadWorldColors.areaMoney,
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              ],
              if (places.isNotEmpty) ...<Widget>[
                const SizedBox(height: ZadSpacing.lg),
                Text(context.l10n.irTopPlaces, style: ZadType.labelLarge),
                const SizedBox(height: ZadSpacing.xs),
                for (final (name, total, count) in places)
                  Padding(
                    padding: const EdgeInsets.only(bottom: ZadSpacing.xs),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: ZadType.bodyMedium,
                          ),
                        ),
                        Text(
                          context.l10n
                              .irPlaceTotal(_money(total), currency, count)
                              .trim(),
                          style: ZadType.bodySmall.copyWith(
                            color: tone.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
              if (changes.isNotEmpty) ...<Widget>[
                const SizedBox(height: ZadSpacing.lg),
                Text(context.l10n.irWhatChanged, style: ZadType.labelLarge),
                const SizedBox(height: ZadSpacing.xs),
                for (final c in changes)
                  Padding(
                    padding: const EdgeInsets.only(bottom: ZadSpacing.xs),
                    child: Text(
                      changeLine(c, context.l10n),
                      style: ZadType.bodyMedium,
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
