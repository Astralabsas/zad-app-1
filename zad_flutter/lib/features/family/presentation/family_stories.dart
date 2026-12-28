/// The family's people, as a row of stories under the house: a big avatar in
/// a ring (alive and breathing when they are online), the name under it, and
/// a «+» at the end that opens the add sheet. A tap on a person opens their
/// sheet.
///
/// Presence is the roster's (`zad_view_family_roster`, same window as
/// `rosterIsOnline`), else the member row's own `last_seen_at`; nothing is
/// guessed. The ring rests under reduced motion.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/components/zad_idle_motion.dart';
import 'package:zad/core/design/components/zad_shop_motion.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/worlds/application/world_views.dart';
import 'package:zad/shared/worlds/domain/family_roster.dart';
import 'package:zad/shared/worlds/presentation/roster_avatar.dart';

/// The row.
class FamilyStories extends ConsumerWidget {
  /// Creates it.
  const new({
    required this.family,
    required this.onOpen,
    this.onAdd,
    super.key,
  });

  /// The family.
  final Family family;

  /// Opens one member (their sheet).
  final ValueChanged<FamilyMember> onOpen;

  /// Opens the add sheet; null hides the «+» tile (children / kids mode).
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final roster = ref.watch(familyRosterProvider).value;
    final now = ref.read(nowProvider)();
    final l = context.l10n;
    final members = <FamilyMember>[
      ...family.members.where((m) => m.userId == _me(ref)),
      ...family.members.where((m) => m.userId != _me(ref)),
    ];
    // Let the row size naturally to its tallest tile so large text never
    // overflows a fixed height.
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: ZadSpacing.gutter),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          for (final (i, m) in members.indexed)
            ZadSlideIn(
              index: i,
              child: _Story(
                member: rosterFromMember(m, roster?.byId(m.id)),
                // The same words the members page says, from the same data.
                status: m.userId == _me(ref)
                    ? l.wsOnlineNow
                    : rosterLastSeenText(
                        l,
                        rosterFromMember(m, roster?.byId(m.id)),
                        now,
                      ),
                online:
                    m.userId == _me(ref) || _online(m, roster?.byId(m.id), now),
                onTap: () => onOpen(m),
              ),
            ),
          if (onAdd case final add?)
            _Story(
              member: null,
              label: l.familyAddLabel,
              online: false,
              onTap: add,
            ),
        ],
      ),
    );
  }

  static String _me(WidgetRef ref) => ref.read(familyControllerProvider).userId;

  static bool _online(FamilyMember m, RosterMember? r, DateTime now) {
    final seen = r?.lastSeenAt ?? m.lastSeenAt;
    return seen != null && now.difference(seen) < kOnlineWindow;
  }
}

/// A member as the roster's widgets draw one: the roster's picture and name
/// when it has them, else the member row's own.
RosterMember rosterFromMember(FamilyMember m, [RosterMember? r]) =>
    RosterMember(
      id: m.id,
      userId: m.userId,
      name: m.alias,
      isMe: r?.isMe ?? false,
      kind: m.role == FamilyRole.child ? 'child' : 'adult',
      role: m.role == FamilyRole.admin
          ? 'admin'
          : m.role == FamilyRole.child
          ? 'child'
          : 'member',
      avatar: r?.avatar ?? m.avatarEmoji,
      lastSeenAt: r?.lastSeenAt ?? m.lastSeenAt,
    );

class _Story extends StatelessWidget {
  const new({
    required this.member,
    required this.online,
    required this.onTap,
    this.label,
    this.status,
  });

  /// «متصل دلوقتي» or «آخر ظهور …»; null on the «+» circle.
  final String? status;

  /// Null draws the «+» circle.
  final RosterMember? member;
  final String? label;
  final bool online;
  final VoidCallback onTap;

  static const double _ring = 72;

  @override
  Widget build(BuildContext context) {
    final m = member;
    final name = m?.name.trim().isNotEmpty == true ? m!.name : (label ?? '');
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: ZadSpacing.md),
      child: Semantics(
        button: true,
        label: status == null ? name : '$name. $status',
        child: InkResponse(
          onTap: onTap,
          radius: 48,
          child: SizedBox(
            width: 88,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (m == null)
                  const _AddCircle(size: _ring)
                else
                  _Ring(
                    size: _ring,
                    online: online,
                    child: RosterAvatar(member: m, size: _ring - 12),
                  ),
                const SizedBox(height: ZadSpacing.xs),
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: ZadType.labelMedium.copyWith(
                    color: ZadColors.ink,
                    fontWeight: online ? FontWeight.w800 : FontWeight.w600,
                  ),
                ),
                if (status != null)
                  Text(
                    status!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: ZadType.labelSmall.copyWith(
                      color: online
                          ? ZadWorldColors.family
                          : ZadColors.inkMuted,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The ring: a gradient while online, breathing; a hairline otherwise.
class _Ring extends StatefulWidget {
  const new({required this.size, required this.online, required this.child});

  final double size;
  final bool online;
  final Widget child;

  @override
  State<_Ring> createState() => _RingState();
}

class _RingState extends State<_Ring> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still =
        MediaQuery.disableAnimationsOf(context) || !ZadIdleMotion.loops;
    if (widget.online && !still) {
      if (!_c.isAnimating) _c.repeat(reverse: true);
    } else {
      _c
        ..stop()
        ..value = 0;
    }
  }

  @override
  void didUpdateWidget(covariant _Ring old) {
    super.didUpdateWidget(old);
    if (old.online != widget.online) didChangeDependencies();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    child: widget.child,
    builder: (context, child) => Container(
      width: widget.size,
      height: widget.size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: widget.online
            ? SweepGradient(
                transform: GradientRotation(_c.value * 1.2),
                colors: const <Color>[
                  ZadWorldColors.family,
                  ZadColors.green600,
                  ZadWorldColors.family,
                ],
              )
            : null,
        color: widget.online ? null : ZadColors.hairline,
        boxShadow: widget.online
            ? <BoxShadow>[
                BoxShadow(
                  color: ZadWorldColors.family.withValues(
                    alpha: 0.18 + 0.2 * _c.value,
                  ),
                  blurRadius: 6 + 8 * _c.value,
                ),
              ]
            : null,
      ),
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: ZadColors.surface,
        ),
        child: child,
      ),
    ),
  );
}

class _AddCircle extends StatelessWidget {
  const new({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: ZadWorldColors.family.withValues(alpha: 0.10),
      border: Border.all(
        color: ZadWorldColors.family.withValues(alpha: 0.5),
        width: 1.5,
      ),
    ),
    child: const Icon(ZadIcons.add, color: ZadWorldColors.family, size: 30),
  );
}
