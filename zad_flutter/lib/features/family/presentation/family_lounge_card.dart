/// The family's living room: `zad_view_family_home` as one card — who lives
/// here and the home's shared numbers, each opening the place that owns it.
///
/// Display only. The server decides what the viewer may see; a value it did
/// not send is not drawn, and no answer draws nothing.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/family/presentation/family_roster_widgets.dart';
import 'package:zad/shared/family/application/family_format.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/worlds/application/world_views.dart';
import 'package:zad/shared/worlds/art/zad_art.dart';
import 'package:zad/shared/worlds/art/zad_art_kinds.dart';
import 'package:zad/shared/worlds/domain/family_roster.dart';
import 'package:zad/shared/worlds/world_card.dart';
import 'package:zad/shared/worlds/zad_world.dart';

/// The card.
class FamilyLoungeCard extends ConsumerWidget {
  /// Creates it.
  const new({required this.onTab, this.showFinancials = true, super.key});

  /// Shows one of the family screen's tabs (1 المهام, 2 الأعضاء).
  final ValueChanged<int> onTab;

  /// False in kids mode: the budget is not drawn.
  final bool showFinancials;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final home = ref.watch(familyHomeProvider).value;
    if (home == null) return const SizedBox.shrink();
    final l = context.l10n;
    final now = ref.read(nowProvider)();

    VoidCallback? world(ZadWorld w) {
      final open = ZadScreens.worldScreen(w);
      return open == null ? null : () => unawaited(open(context));
    }

    String count(double v) => NumberFormat('#,##0', 'en').format(v);

    final rows = <Widget>[
      for (final (key, art, label, onTap)
          in <(String, ZadIconArt, String, VoidCallback?)>[
            (
              'inventory_items',
              ZadIconArt.pantry,
              l.familyLoungeInventory,
              world(ZadWorld.inv),
            ),
            (
              'medicines_visible',
              ZadIconArt.pill,
              l.familyLoungeMedicines,
              world(ZadWorld.ph),
            ),
            (
              'chores_open',
              ZadIconArt.star,
              l.familyLoungeChores,
              () => onTab(1),
            ),
            ('adults', ZadIconArt.family, l.familyLoungeAdults, () => onTab(2)),
            if (showFinancials)
              (
                'budget_total',
                ZadIconArt.coin,
                l.familyLoungeBudget,
                world(ZadWorld.budget),
              ),
          ])
        if (home.numbers[key] case final value?)
          _NumberRow(
            key: ValueKey<String>('lounge-$key'),
            art: art,
            label: label,
            value: key == 'budget_total'
                ? familyMoney(value, familyCurrency(ref))
                : count(value),
            onTap: onTap,
          ),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        ZadSpacing.gutter,
        ZadSpacing.sm,
        ZadSpacing.gutter,
        0,
      ),
      child: ZadWorldCard(
        key: const ValueKey<String>('family-lounge'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                ZadArt.icon(ZadIconArt.house, size: 32),
                const SizedBox(width: ZadSpacing.sm),
                Expanded(
                  child: Text(l.familyLoungeTitle, style: ZadType.titleMedium),
                ),
              ],
            ),
            if (home.members.isNotEmpty) ...<Widget>[
              const SizedBox(height: ZadSpacing.md),
              Wrap(
                spacing: ZadSpacing.md,
                runSpacing: ZadSpacing.md,
                children: <Widget>[
                  for (final m in home.members) _Seat(member: m, now: now),
                ],
              ),
            ],
            if (rows.isNotEmpty) ...<Widget>[
              const SizedBox(height: ZadSpacing.sm),
              ...rows,
            ],
          ],
        ),
      ),
    );
  }
}

/// One member in the room. Presence shows only when the server sent a
/// sighting.
class _Seat extends StatelessWidget {
  const new({required this.member, required this.now});

  final RosterMember member;
  final DateTime now;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 84,
    child: Column(
      children: <Widget>[
        RosterAvatar(
          member: member,
          size: 48,
          online: member.lastSeenAt == null
              ? null
              : rosterIsOnline(member, now),
        ),
        const SizedBox(height: ZadSpacing.xs),
        Text(
          member.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: ZadType.labelLarge,
        ),
        if (member.lastSeenAt != null)
          Text(
            rosterLastSeenText(context.l10n, member, now),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: ZadType.labelSmall.copyWith(color: ZadColors.inkMuted),
          ),
      ],
    ),
  );
}

/// One of the home's numbers; a row with nowhere to go has no chevron.
class _NumberRow extends StatelessWidget {
  const new({
    required this.art,
    required this.label,
    required this.value,
    required this.onTap,
    super.key,
  });

  final ZadIconArt art;
  final String label;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Row(
        children: <Widget>[
          ZadArt.icon(art, size: 28),
          const SizedBox(width: ZadSpacing.sm),
          Expanded(child: Text(label, style: ZadType.bodyMedium)),
          const SizedBox(width: ZadSpacing.sm),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: ZadType.titleSmall.copyWith(color: ZadWorldColors.family),
            ),
          ),
          if (onTap != null)
            Icon(Icons.chevron_left_rounded, color: ZadColors.inkMuted),
        ],
      ),
    ),
  );
}
