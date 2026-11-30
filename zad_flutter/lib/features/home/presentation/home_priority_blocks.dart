/// What Home's first screen is made of besides the money: the family strip,
/// the critical-shortages card and the «شوف أكتر» fold that holds the rest.
///
/// Read-only: each block shows what an existing provider already knows (the
/// roster, the pantry's own shortage rule, the pharmacy's own flags) and
/// decides nothing.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/components/zad_network_image.dart';
import 'package:zad/core/design/components/zad_pressable.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/inventory/application/pantry_controller.dart';
import 'package:zad/shared/inventory/domain/shopping_item.dart';
import 'package:zad/shared/navigation/destinations.dart';
import 'package:zad/shared/navigation/shell_navigation.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/pharmacy/application/pharmacy_controller.dart';
import 'package:zad/shared/worlds/application/world_views.dart';
import 'package:zad/shared/worlds/domain/family_roster.dart';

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
          SizedBox(
            height: 92,
            child: ListView.separated(
              key: const ValueKey<String>('home-family-strip'),
              scrollDirection: Axis.horizontal,
              itemCount: roster.members.length,
              separatorBuilder: (_, _) => const SizedBox(width: ZadSpacing.md),
              itemBuilder: (context, i) => _Face(
                member: roster.members[i],
                now: now,
                onTap: () => ref
                    .read(shellNavigationProvider.notifier)
                    .open(ShellTab.family),
              ),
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
    final l10n = context.l10n;
    final seen = member.lastSeenAt;
    final d = seen == null ? null : now.difference(seen);
    final online = d != null && d < kOnlineWindow;
    final status = d == null
        ? l10n.wsLastSeenNever
        : online
        ? l10n.wsOnlineNow
        : l10n.wsLastSeen(
            d.inMinutes < 60
                ? l10n.wsAgoMinutes(d.inMinutes)
                : d.inHours < 24
                ? l10n.wsAgoHours(d.inHours)
                : l10n.wsAgoDays(d.inDays),
          );
    final a = member.avatar;
    final initial = Container(
      width: 48,
      height: 48,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: ZadWorldColors.family.withValues(alpha: 0.85),
      ),
      child: Text(
        a != null && !member.avatarIsUrl
            ? a
            : (member.name.characters.firstOrNull ?? '?').toUpperCase(),
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
          fontSize: a != null && !member.avatarIsUrl ? 24 : 19,
        ),
      ),
    );
    return ZadPressable(
      onPressed: onTap,
      child: SizedBox(
        width: 76,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            SizedBox(
              width: 48,
              height: 48,
              child: Stack(
                clipBehavior: Clip.none,
                children: <Widget>[
                  if (member.avatarIsUrl)
                    ClipOval(
                      child: ZadNetworkImage(
                        a!,
                        width: 48,
                        height: 48,
                        fit: BoxFit.cover,
                        fallback: initial,
                      ),
                    )
                  else
                    initial,
                  PositionedDirectional(
                    end: 0,
                    bottom: 0,
                    child: Container(
                      key: const ValueKey<String>('home-presence-dot'),
                      width: 13,
                      height: 13,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: online ? ZadColors.green600 : ZadColors.inkMuted,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Text(
              member.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ZadType.labelMedium.copyWith(fontWeight: FontWeight.w700),
            ),
            Text(
              status,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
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

/// What is out or past its date in the pantry, and the medicines that are
/// out, running out or expired — by the pantry's and the pharmacy's own
/// rules. Draws nothing when neither has anything critical.
class HomeCriticalCard extends ConsumerWidget {
  /// Creates the card.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pantry = ref.watch(
      pantryControllerProvider.select(
        (v) => v.shortages
            .where((s) => s.priority == ShoppingPriority.high)
            .length,
      ),
    );
    final today = ref.read(nowProvider)();
    final meds = ref.watch(
      pharmacyControllerProvider.select(
        (v) => v.medicines.where((m) {
          if (m.isFinishedCourse) return false;
          final exp = m.expiryDate;
          return m.isOutOfStock ||
              m.isRunningOut ||
              (exp != null && exp.isBefore(today));
        }).length,
      ),
    );
    if (pantry == 0 && meds == 0) return const SizedBox.shrink();
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.only(bottom: ZadSpacing.lg),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: ZadColors.surface,
          borderRadius: BorderRadius.circular(ZadRadii.card),
          border: Border.all(
            color: ZadColors.terracottaRust.withValues(alpha: 0.5),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(ZadSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(ZadIcons.inventory, color: ZadColors.terracottaRust),
                  const SizedBox(width: ZadSpacing.sm),
                  Text(
                    l10n.homeCriticalTitle,
                    style: ZadType.titleMedium.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              if (pantry > 0)
                _Line(
                  text: l10n.homeCriticalPantry(pantry),
                  onTap: () => ZadScreens.showHouseholdSection(
                    context,
                    HouseholdSection.pantry,
                  ),
                ),
              if (meds > 0)
                _Line(
                  text: l10n.homeCriticalMeds(meds),
                  onTap: () => ZadScreens.showHouseholdSection(
                    context,
                    HouseholdSection.pharmacy,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const new({required this.text, required this.onTap});

  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ZadPressable(
    onPressed: onTap,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Text(text, style: ZadType.bodyMedium),
      ),
    ),
  );
}

/// «شوف أكتر»: closed on every visit, it holds [children] in their order and
/// builds none of them until it is opened.
class HomeSeeMore extends StatefulWidget {
  /// Creates the fold.
  const new({required this.children, super.key});

  /// The blocks, in the order Home has always shown them.
  final List<Widget> children;

  @override
  State<HomeSeeMore> createState() => _HomeSeeMoreState();
}

class _HomeSeeMoreState extends State<HomeSeeMore> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (_open) ...widget.children,
        Center(
          child: TextButton.icon(
            key: const ValueKey<String>('home-see-more'),
            style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
            onPressed: () => setState(() => _open = !_open),
            icon: Icon(_open ? Icons.expand_less : Icons.expand_more),
            label: Text(_open ? l10n.homeSeeLess : l10n.homeSeeMore),
          ),
        ),
        const SizedBox(height: ZadSpacing.lg),
      ],
    );
  }
}
