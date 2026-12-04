/// «تقرير الأسبوع» (E8.1): the parent's weekly report per child, in the kids
/// tab. Read only: the cron writes `zad_parent_digests`, the policy lets the
/// parent read their own rows.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/components/zad_card.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/family/presentation/parent_report_scene.dart';
import 'package:zad/shared/family/application/family_format.dart';
import 'package:zad/shared/family/application/parent_digest_provider.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/family/domain/parent_digest.dart';
import 'package:zad/shared/worlds/art/zad_art.dart';
import 'package:zad/shared/worlds/art/zad_art_kinds.dart';

/// The newest report of each child, then the earlier weeks folded away.
///
/// The caller decides who sees it (a parent only); the server also returns
/// only the signed-in parent's own rows.
class ParentReportSection extends ConsumerWidget {
  /// Creates the section.
  const new({required this.family, super.key});

  /// The family, to name a child whose report carries no alias.
  final Family family;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final digests = ref.watch(parentDigestsProvider);
    final currency = familyCurrency(ref);
    // A failed read is quiet: this section is an extra, not the tab.
    if (digests.hasError && !digests.hasValue) return const SizedBox.shrink();
    final rows = digests.value;
    final phase = rows == null
        ? ParentReportPhase.waiting
        : rows.isEmpty
        ? ParentReportPhase.empty
        : ParentReportPhase.ready;

    final latest = <ParentDigest>[];
    final earlier = <ParentDigest>[];
    final seen = <String>{};
    for (final d in rows ?? const <ParentDigest>[]) {
      (seen.add(d.childUserId) ? latest : earlier).add(d);
    }

    String nameOf(ParentDigest d) {
      final alias = d.childAlias?.trim();
      if (alias != null && alias.isNotEmpty) return alias;
      for (final m in family.members) {
        if (m.userId == d.childUserId && m.alias.trim().isNotEmpty) {
          return m.alias.trim();
        }
      }
      return l.parentReportChildFallback;
    }

    return Padding(
      key: const ValueKey<String>('parent-report-section'),
      padding: const EdgeInsets.only(bottom: ZadSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(l.parentReportTitle, style: ZadType.titleMedium),
          const SizedBox(height: ZadSpacing.xs),
          Text(
            l.parentReportSubtitle,
            style: ZadType.bodyMedium.copyWith(color: ZadColors.inkMuted),
          ),
          const SizedBox(height: ZadSpacing.sm),
          ParentReportScene(phase: phase),
          for (final d in latest)
            Padding(
              padding: const EdgeInsets.only(top: ZadSpacing.sm),
              child: _DigestCard(
                digest: d,
                name: nameOf(d),
                currency: currency,
                full: true,
              ),
            ),
          if (earlier.isNotEmpty)
            Theme(
              data: Theme.of(context)
                  .copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                key: const ValueKey<String>('parent-report-earlier'),
                tilePadding: EdgeInsets.zero,
                title: Text(
                  l.parentReportEarlier,
                  style: ZadType.labelLarge.copyWith(color: ZadColors.slate),
                ),
                children: <Widget>[
                  for (final d in earlier)
                    Padding(
                      padding: const EdgeInsets.only(bottom: ZadSpacing.sm),
                      child: _DigestCard(
                        digest: d,
                        name: nameOf(d),
                        currency: currency,
                        full: false,
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _DigestCard extends StatelessWidget {
  const new({
    required this.digest,
    required this.name,
    required this.currency,
    required this.full,
  });

  final ParentDigest digest;
  final String name;
  final String currency;

  /// The latest week shows every line; an earlier one only the short ones.
  final bool full;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final delta = digest.deltaVsPrevPct;
    final (deltaText, deltaColor) = switch (delta) {
      null => (l.parentReportDeltaNone, ZadColors.inkMuted),
      // Colour follows the direction: more spending is a warning, less is
      // calm, and the sign itself is only in the words.
      > 0 => (l.parentReportDeltaUp(_pct(delta)), ZadColors.terracottaRust),
      < 0 => (l.parentReportDeltaDown(_pct(-delta)), ZadColors.forestEmerald),
      _ => (l.parentReportDeltaFlat, ZadColors.slate),
    };
    final summary = digest.summaryText?.trim();
    final category = digest.topCategory?.trim();
    return ZadCard(
      key: ValueKey<String>(
        'parent-report-${digest.childUserId}-${digest.weekStart}',
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              ZadArt.icon(
                full ? ZadIconArt.chart : ZadIconArt.calendar,
                size: 32,
              ),
              const SizedBox(width: ZadSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(name, style: ZadType.titleSmall),
                    Text(
                      l.parentReportWeekOf(digest.weekStart),
                      style: ZadType.labelSmall.copyWith(
                        color: ZadColors.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (full && summary != null && summary.isNotEmpty) ...<Widget>[
            const SizedBox(height: ZadSpacing.xs),
            Text(summary, style: ZadType.bodyMedium),
          ],
          const SizedBox(height: ZadSpacing.sm),
          Text(
            '${l.parentReportSpent(familyMoney(digest.totalSpent, currency))}'
            ' · ${l.parentReportTxCount(digest.txCount)}',
            style: ZadType.bodyMedium,
          ),
          if (category != null && category.isNotEmpty)
            Text(
              l.parentReportTopCategory(category),
              style: ZadType.bodySmall.copyWith(color: ZadColors.slate),
            ),
          Text(deltaText, style: ZadType.bodySmall.copyWith(color: deltaColor)),
          if (digest.dailyLimitExceeded > 0)
            Text(
              l.parentReportLimitExceeded(digest.dailyLimitExceeded),
              style: ZadType.bodySmall.copyWith(
                color: ZadColors.terracottaRust,
              ),
            ),
        ],
      ),
    );
  }

  static String _pct(double v) =>
      v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(1);
}
