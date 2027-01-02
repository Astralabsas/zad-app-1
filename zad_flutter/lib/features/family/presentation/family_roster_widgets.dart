/// The roster's pieces: the avatar with its presence dot, the «آخر ظهور»
/// line, the chips that show only when the server sent a number, and the
/// member sheet's sections from `zad_view_family`.
///
/// Every value is the server's — `zad_view_family_roster` decides what the
/// viewer may see, and a hidden value arrives as null, so it is not drawn.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/worlds/application/world_views.dart';
import 'package:zad/shared/worlds/domain/family_roster.dart';
import 'package:zad/shared/worlds/presentation/roster_avatar.dart';
import 'package:zad/shared/worlds/presentation/world_status_card.dart';
import 'package:zad/shared/worlds/presentation/world_status_cards.dart';

/// Who [RosterAvatar] draws for the family row [m]: the server's roster entry
/// [r] when it has one, so every screen shows the same face.
RosterMember familyFace(FamilyMember m, RosterMember? r) => RosterMember(
  id: m.id,
  userId: m.userId,
  name: r?.name ?? m.alias,
  isMe: r?.isMe ?? false,
  kind: r?.kind ?? (m.memberKind == 'child' ? 'child' : 'adult'),
  role: r?.role ?? m.role.wireName,
  avatar: r?.avatar ?? m.avatarEmoji,
);

/// [member]'s open tasks with Zad, beside the [openChores] the screens list.
/// The server's `open_tasks` is both together; only the number is shared.
int tasksWithZad(RosterMember? member, int openChores) {
  final n = (member?.openTasks ?? 0) - openChores;
  return n > 0 ? n : 0;
}

/// The «آخر ظهور» line and the missed-doses / open-tasks chips. A null count
/// draws nothing.
class RosterInfo extends StatelessWidget {
  /// Creates the block.
  const new({
    required this.member,
    required this.now,
    required this.openChores,
    super.key,
  });

  /// The member.
  final RosterMember member;

  /// The family's chores still open on them.
  final int openChores;

  /// The clock.
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final chips = <Widget>[
      if (member.missedDoses case final n?)
        _Chip(
          key: const ValueKey<String>('roster-chip-missed'),
          text: l.wsMemberMissed(n),
          alert: n > 0,
        ),
      if (member.openTasks != null)
        _Chip(
          key: const ValueKey<String>('roster-chip-tasks'),
          text: l.wsMemberTasks(openChores),
        ),
      if (tasksWithZad(member, openChores) case final n when n > 0)
        _Chip(
          key: const ValueKey<String>('roster-chip-zad-tasks'),
          text: l.profileTasksWithZad(n),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          rosterLastSeenText(l, member, now),
          key: const ValueKey<String>('roster-last-seen'),
          style: ZadType.labelSmall.copyWith(color: ZadColors.inkMuted),
        ),
        if (chips.isNotEmpty) ...<Widget>[
          const SizedBox(height: ZadSpacing.xs),
          Wrap(
            spacing: ZadSpacing.sm,
            runSpacing: ZadSpacing.xs,
            children: chips,
          ),
        ],
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  const new({required this.text, this.alert = false, super.key});

  final String text;
  final bool alert;

  @override
  Widget build(BuildContext context) {
    final color = alert ? ZadColors.terracottaRust : ZadColors.inkMuted;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(text, style: ZadType.labelSmall.copyWith(color: color)),
    );
  }
}

/// The member sheet's sections from `zad_view_family(member)`: the numbers
/// the server allowed, and its actions. Nothing while it loads or when the
/// answer is `ok: false` (no consent, not deployed).
class MemberViewSections extends ConsumerWidget {
  /// Creates the sections.
  const new({required this.memberId, super.key});

  /// The member the view is for.
  final String memberId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final v = ref.watch(memberViewProvider(memberId)).value;
    if (v == null) return const SizedBox.shrink();
    final l = context.l10n;
    String n(String k) => NumberFormat('#,##0', 'en').format(v.numbers[k]);
    final lines = <(String, String)>[
      for (final (key, label) in <(String, String)>[
        ('medicines_active', l.wsMedicines),
        ('spent_30d', l.wsNumSpent30d),
        ('appointments_7d', l.wsNumAppts7d),
        ('goals_active', l.wsNumGoals),
        ('inventory_items', l.wsNumInventory),
        ('low_stock', l.wsLowStock),
      ])
        if (v.numbers[key] != null) (label, n(key)),
    ];
    final actions = worldActions(context, v.actions);
    if (lines.isEmpty && actions.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: ZadSpacing.xl),
      child: Column(
        key: const ValueKey<String>('member-view-sections'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(
                ZadIcons.selected,
                size: 18,
                color: ZadWorldColors.family,
              ),
              const SizedBox(width: 6),
              Text(l.wsMemberDetails, style: ZadType.titleSmall),
            ],
          ),
          const SizedBox(height: ZadSpacing.sm),
          for (final (label, value) in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: ZadSpacing.xs),
              child: Row(
                children: <Widget>[
                  Expanded(child: Text(label, style: ZadType.bodyMedium)),
                  Text(value, style: ZadType.titleSmall),
                ],
              ),
            ),
          if (actions.isNotEmpty)
            Wrap(
              spacing: ZadSpacing.sm,
              children: <Widget>[
                for (final WorldStatusAction a in actions)
                  ActionChip(label: Text(a.label), onPressed: a.onTap),
              ],
            ),
        ],
      ),
    );
  }
}
