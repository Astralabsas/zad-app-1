/// The family on Home: a face, a name and who is online, from the roster.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/components/zad_pressable.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/navigation/shell_navigation.dart';
import 'package:zad/shared/worlds/application/world_views.dart';
import 'package:zad/shared/worlds/domain/family_roster.dart';
import 'package:zad/shared/worlds/presentation/roster_avatar.dart';

/// A compact row of the family: a face, a name and «متصل» or «آخر ظهور».
/// Draws nothing for a customer with no family (or while the roster has not
/// come), so Home never shows an empty strip.
class HomeFamilyStrip extends ConsumerWidget {
  /// Creates the strip.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final roster = ref.watch(familyRosterProvider).value;
    // Alone in the roster is the same as no family.
    if (roster == null || roster.members.length < 2) {
      return const SizedBox.shrink();
    }
    final now = ref.read(nowProvider)();
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.only(bottom: ZadSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            l10n.homeFamilyStripTitle,
            style: ZadType.labelLarge.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: ZadSpacing.sm),
          // A row, not a fixed height: a long «آخر ظهور» wraps and is never
          // cut off.
          SingleChildScrollView(
            key: const ValueKey<String>('home-family-strip'),
            scrollDirection: Axis.horizontal,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: ZadSpacing.md,
              children: <Widget>[
                for (final m in roster.members)
                  _Face(
                    member: m,
                    now: now,
                    onTap: () => ref
                        .read(shellNavigationProvider.notifier)
                        .open(ShellTab.family),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Face extends StatelessWidget {
  const new({required this.member, required this.now, required this.onTap});

  final RosterMember member;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final online = rosterIsOnline(member, now);
    return ZadPressable(
      onPressed: onTap,
      child: SizedBox(
        width: 88,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            RosterAvatar(
              member: member,
              size: 48,
              online: online,
              dotKey: const ValueKey<String>('home-presence-dot'),
            ),
            const SizedBox(height: 4),
            Text(
              member.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ZadType.labelMedium.copyWith(fontWeight: FontWeight.w700),
            ),
            Text(
              rosterLastSeenText(context.l10n, member, now),
              textAlign: TextAlign.center,
              style: ZadType.labelSmall.copyWith(
                color: online ? ZadColors.green600 : ZadColors.inkMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
