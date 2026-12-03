/// What the father sees of the household's stock, and of a member who is far
/// away (a student abroad, an expat): two cards that only draw what the server
/// sent. `zad_view_family_stock` and `zad_view_remote_member` decide who may
/// see what — a minor and a stranger get nothing, a child is a guardian's only,
/// money and medicines wait for the member's consent and say so.
///
/// No sums here, no rules: counts, names and amounts arrive ready.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/affiliate/domain/buy_item.dart';
import 'package:zad/shared/affiliate/presentation/amazon_named_buys.dart';
import 'package:zad/shared/family/data/family_shares_remote.dart';
import 'package:zad/shared/family/domain/family_share.dart';
import 'package:zad/shared/worlds/application/family_stock_views.dart';
import 'package:zad/shared/worlds/application/world_views.dart';
import 'package:zad/shared/worlds/art/zad_art.dart';
import 'package:zad/shared/worlds/art/zad_art_kinds.dart';
import 'package:zad/shared/worlds/world_card.dart';

String _n(num v) => NumberFormat('#,##0.##', 'en').format(v);

/// A label with its number, at least 48dp tall.
class _Stat extends StatelessWidget {
  const new({required this.label, required this.value, this.warn = false});

  final String label;
  final int value;
  final bool warn;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$label ${_n(value)}',
    excludeSemantics: true,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48, minWidth: 96),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            _n(value),
            style: ZadType.titleMedium.copyWith(
              color: warn && value > 0
                  ? ZadColors.terracottaRust
                  : ZadWorldColors.family,
            ),
          ),
          Text(
            label,
            style: ZadType.labelMedium.copyWith(color: ZadColors.inkMuted),
          ),
        ],
      ),
    ),
  );
}

/// The household's stock for the father: the counts, what is closest to
/// running out, and who holds what. Draws nothing without an answer (a minor).
class FamilyStockCard extends ConsumerWidget {
  /// Creates it.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stock = ref.watch(familyStockProvider).value;
    if (stock == null) return const SizedBox.shrink();
    final l = context.l10n;
    final roster = ref.watch(familyRosterProvider).value;
    String nameOf(String userId) {
      final m = roster?.members.where((x) => x.userId == userId).firstOrNull;
      return (m == null || m.name.isEmpty) ? '' : m.name;
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        ZadSpacing.gutter,
        ZadSpacing.sm,
        ZadSpacing.gutter,
        0,
      ),
      child: ZadWorldCard(
        key: const ValueKey<String>('family-stock'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                ZadArt.icon(ZadIconArt.pantry, size: 32),
                const SizedBox(width: ZadSpacing.sm),
                Expanded(
                  child: Text(l.familyStockTitle, style: ZadType.titleMedium),
                ),
              ],
            ),
            const SizedBox(height: ZadSpacing.sm),
            if (stock.items == 0)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: ZadSpacing.sm),
                child: Text(
                  l.familyStockEmpty,
                  key: const ValueKey<String>('family-stock-empty'),
                  style: ZadType.bodyMedium.copyWith(color: ZadColors.inkMuted),
                ),
              )
            else ...<Widget>[
              Wrap(
                spacing: ZadSpacing.md,
                children: <Widget>[
                  _Stat(label: l.familyStockItems, value: stock.items),
                  _Stat(label: l.familyStockLow, value: stock.low, warn: true),
                  _Stat(label: l.familyStockOut, value: stock.out, warn: true),
                  _Stat(
                    label: l.familyStockExpiring,
                    value: stock.expiring,
                    warn: true,
                  ),
                ],
              ),
              if (stock.lowItems.isNotEmpty) ...<Widget>[
                const SizedBox(height: ZadSpacing.sm),
                Text(l.familyStockLowListTitle, style: ZadType.labelLarge),
                const SizedBox(height: ZadSpacing.xs),
                Wrap(
                  spacing: ZadSpacing.sm,
                  runSpacing: ZadSpacing.xs,
                  children: <Widget>[
                    for (final i in stock.lowItems)
                      Chip(
                        label: Text(l.familyStockLowItem(i.name, i.quantity)),
                        visualDensity: VisualDensity.standard,
                        materialTapTargetSize: MaterialTapTargetSize.padded,
                      ),
                  ],
                ),
                AmazonNamedBuys(
                  items: <BuyItem>[
                    for (final i in stock.lowItems)
                      (name: i.name, category: null),
                  ],
                  sourceScreen: 'family_stock',
                ),
              ],
              if (stock.members.length > 1) ...<Widget>[
                const SizedBox(height: ZadSpacing.sm),
                Text(l.familyStockByMember, style: ZadType.labelLarge),
                for (final m in stock.members)
                  ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            nameOf(m.userId),
                            style: ZadType.bodyMedium,
                          ),
                        ),
                        Text(
                          l.familyStockMemberLine(m.items, m.low),
                          style: ZadType.bodySmall.copyWith(
                            color: ZadColors.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

/// A member who is away, on their profile: their stock, medicines and
/// spending as far as the server lets this viewer see. A part that waits for
/// consent says so (it never reads «none»). Draws nothing without an answer.
class RemoteMemberCard extends ConsumerWidget {
  /// Creates it for the member's [userId].
  const new({required this.userId, super.key});

  /// The member's account.
  final String userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (userId.isEmpty) return const SizedBox.shrink();
    final v = ref.watch(remoteMemberViewProvider(userId)).value;
    // Only a member the server flagged as away gets this card.
    if (v == null || !v.isRemote) return const SizedBox.shrink();
    final l = context.l10n;
    final cur = v.currency == null ? '' : ' ${v.currency}';

    Widget section(ZadIconArt art, String title, List<Widget> body) => Padding(
      padding: const EdgeInsets.only(top: ZadSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              ZadArt.icon(art, size: 24),
              const SizedBox(width: ZadSpacing.sm),
              Expanded(child: Text(title, style: ZadType.labelLarge)),
            ],
          ),
          const SizedBox(height: ZadSpacing.xs),
          ...body,
        ],
      ),
    );
    Text line(String t) => Text(t, style: ZadType.bodyMedium);
    Text waits(String t) =>
        Text(t, style: ZadType.bodyMedium.copyWith(color: ZadColors.inkMuted));

    return ZadWorldCard(
      key: const ValueKey<String>('remote-member'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              ZadArt.icon(ZadIconArt.passport, size: 32),
              const SizedBox(width: ZadSpacing.sm),
              Expanded(
                child: Text(l.remoteMemberTitle, style: ZadType.titleMedium),
              ),
              Container(
                key: const ValueKey<String>('remote-badge'),
                padding: const EdgeInsets.symmetric(
                  horizontal: ZadSpacing.sm,
                  vertical: ZadSpacing.xs,
                ),
                decoration: BoxDecoration(
                  color: ZadWorldColors.family.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  l.remoteBadge,
                  style: ZadType.labelMedium.copyWith(
                    color: ZadWorldColors.family,
                  ),
                ),
              ),
            ],
          ),
          section(ZadIconArt.pantry, l.remoteStockTitle, <Widget>[
            if (v.stockItems == 0)
              waits(l.remoteStockEmpty)
            else ...<Widget>[
              line(l.remoteStockLine(v.stockItems, v.stockLow)),
              if (v.lowItems.isNotEmpty)
                Text(
                  v.lowItems
                      .map((i) => l.familyStockLowItem(i.name, i.quantity))
                      .join(' · '),
                  style: ZadType.bodySmall.copyWith(color: ZadColors.inkMuted),
                ),
              AmazonNamedBuys(
                items: <BuyItem>[
                  for (final i in v.lowItems) (name: i.name, category: null),
                ],
                sourceScreen: 'family_stock',
              ),
            ],
          ]),
          if (v.sections.contains('medicines'))
            section(ZadIconArt.pill, l.remoteMedicinesTitle, <Widget>[
              line(
                l.remoteMedicinesLine(
                  v.medicinesActive ?? 0,
                  v.missedDoses ?? 0,
                ),
              ),
              if ((v.medicinesLow ?? 0) > 0)
                line(l.remoteMedicinesLowLine(v.medicinesLow!)),
            ])
          else if (v.locked.contains('medicines'))
            section(ZadIconArt.pill, l.remoteMedicinesTitle, <Widget>[
              waits(l.remoteLockedMedicines),
            ]),
          if (v.sections.contains('spending') && v.spent30d != null)
            section(ZadIconArt.coin, l.remoteSpendingTitle, <Widget>[
              Text(
                '${_n(v.spent30d!)}$cur',
                style: ZadType.titleSmall.copyWith(
                  color: ZadWorldColors.family,
                ),
              ),
              for (final s in v.topSpend)
                Text(
                  '${s.category}: ${_n(s.amount)}$cur',
                  style: ZadType.bodySmall.copyWith(color: ZadColors.inkMuted),
                ),
            ])
          else if (v.locked.contains('spending'))
            section(ZadIconArt.coin, l.remoteSpendingTitle, <Widget>[
              waits(l.remoteLockedSpending),
            ]),
          if (v.pending.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: ZadSpacing.sm),
              child: Text(
                l.remoteAskPending,
                key: const ValueKey<String>('remote-ask-pending'),
                style: ZadType.bodySmall.copyWith(color: ZadColors.inkMuted),
              ),
            ),
          if (v.askable.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: ZadSpacing.sm),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: FilledButton(
                  key: const ValueKey<String>('remote-ask'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(96, 48),
                  ),
                  onPressed: () => _ask(context, ref, v.askable),
                  child: Text(l.remoteAskAction),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// The existing consent flow (`zad_family_request_share`): the server
  /// decides who may ask and for what; this only sends the locked parts.
  Future<void> _ask(
    BuildContext context,
    WidgetRef ref,
    Set<String> parts,
  ) async {
    final l = context.l10n;
    final messenger = ScaffoldMessenger.maybeOf(context);
    String say;
    try {
      await ref.read(familySharesRemoteProvider).request(
        userId,
        <FamilyShareScope>{
          for (final p in parts)
            if (FamilyShareScope.fromWire(p) case final FamilyShareScope s) s,
        },
      );
      say = l.remoteAskSent;
    } on Object {
      say = l.remoteAskFailed;
    }
    ref
      ..invalidate(remoteMemberViewProvider(userId))
      ..invalidate(familySharesProvider);
    messenger?.showSnackBar(SnackBar(content: Text(say)));
  }
}
