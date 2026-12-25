/// A family member's face, one drawing for every screen: their photo, their
/// emoji or an app character, with the presence dot, and the last-seen words.
library;

import 'package:flutter/material.dart';
import 'package:zad/core/design/components/zad_network_image.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/worlds/domain/family_roster.dart';
import 'package:zad/shared/worlds/presentation/family_characters.dart';

/// Whether [m] is the viewer, or was seen inside the online window of [now].
bool rosterIsOnline(RosterMember m, DateTime now) =>
    m.isMe ||
    m.lastSeenAt != null && now.difference(m.lastSeenAt!) < kOnlineWindow;

/// «متصل دلوقتي» or «آخر ظهور …»; null-safe for a member never seen.
String rosterLastSeenText(ZadL10n l, RosterMember m, DateTime now) {
  if (m.isMe) return l.wsOnlineNow;
  final seen = m.lastSeenAt;
  if (seen == null) return l.wsLastSeenNever;
  final d = now.difference(seen);
  if (d < kOnlineWindow) return l.wsOnlineNow;
  final ago = d.inMinutes < 60
      ? l.wsAgoMinutes(d.inMinutes)
      : d.inHours < 24
      ? l.wsAgoHours(d.inHours)
      : l.wsAgoDays(d.inDays);
  return l.wsLastSeen(ago);
}

/// The member's picture, emoji or app character; with a presence dot
/// when [online] is given.
class RosterAvatar extends StatelessWidget {
  /// Creates the avatar.
  const new({
    required this.member,
    this.size = 56,
    this.online,
    this.dotKey = const ValueKey<String>('roster-presence-dot'),
    super.key,
  });

  /// The member.
  final RosterMember member;

  /// The diameter.
  final double size;

  /// Whether to draw the dot, and its colour: true green, false grey.
  final bool? online;

  /// The dot's key.
  final Key dotKey;

  @override
  Widget build(BuildContext context) {
    final a = member.avatar;
    // Another picture: a photo (below), else their emoji, else their character.
    final initial = a == null || member.avatarIsUrl
        ? FamilyCharacter(member: member, size: size)
        : Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: ZadWorldColors.family.withValues(alpha: 0.85),
            ),
            child: Text(
              a,
              key: const ValueKey<String>('roster-avatar-text'),
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: size * 0.5,
              ),
            ),
          );
    final face = member.avatarIsUrl
        ? ClipOval(
            child: ZadNetworkImage(
              a!,
              width: size,
              height: size,
              fit: BoxFit.cover,
              fallback: initial,
            ),
          )
        : initial;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          face,
          if (online != null)
            PositionedDirectional(
              end: 0,
              bottom: 0,
              child: Container(
                key: dotKey,
                width: size * 0.26,
                height: size * 0.26,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: online! ? ZadColors.green600 : ZadColors.inkMuted,
                  border: Border.all(color: Colors.white, width: 2),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
