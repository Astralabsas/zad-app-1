/// «شات العيلة» on the family home: who wrote last and what, or who is typing
/// now, with the chat's drawing; a tap opens the chat as its own page.
///
/// Read-only over `familyLifeControllerProvider`. The unread number is counted
/// on the phone (`family_chat_read.dart`): the server keeps read receipts for
/// the sender's messages only.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/family/application/family_chat_read.dart';
import 'package:zad/shared/family/application/family_life_controller.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/worlds/art/zad_art.dart';
import 'package:zad/shared/worlds/art/zad_art_kinds.dart';
import 'package:zad/shared/worlds/world_card.dart';

/// The card.
class FamilyChatCard extends ConsumerStatefulWidget {
  /// Creates it.
  const new({
    required this.family,
    required this.me,
    required this.onOpen,
    super.key,
  });

  /// The family.
  final Family family;

  /// The viewer's member row.
  final FamilyMember me;

  /// Opens the chat page.
  final VoidCallback onOpen;

  @override
  ConsumerState<FamilyChatCard> createState() => _FamilyChatCardState();
}

class _FamilyChatCardState extends ConsumerState<FamilyChatCard> {
  @override
  void initState() {
    super.initState();
    // A chat seen for the first time starts with nothing unread.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        ref
            .read(familyChatReadProvider.notifier)
            .ensureBaseline(widget.me.id, widget.family.id),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final family = widget.family;
    final me = widget.me;
    final onOpen = widget.onOpen;
    final l = context.l10n;
    final unread = ref.watch(
      familyChatUnreadProvider((me: me.id, familyId: family.id)),
    );
    final view = ref.watch(familyLifeControllerProvider);
    final typing = <String>[
      for (final m in family.members)
        if (m.id != me.id && view.chat.typing.contains(m.id)) m.alias,
    ];
    final last = view.messages.isEmpty ? null : view.messages.last;
    final String line;
    var live = false;
    if (typing.isNotEmpty) {
      line = l.familyChatCardTyping(typing.first);
      live = true;
    } else if (last == null) {
      line = l.familyChatCardEmpty;
    } else {
      final who = last.senderId == me.id
          ? l.familyChatCardYou
          : last.isFromZad
          ? 'Zad'
          : family.members
                    .where((m) => m.id == last.senderId)
                    .firstOrNull
                    ?.alias ??
                '';
      final text = last.message.trim().isEmpty
          ? l.familyChatCardMedia
          : last.message.trim();
      line = who.isEmpty ? text : '$who: $text';
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        ZadSpacing.gutter,
        ZadSpacing.lg,
        ZadSpacing.gutter,
        0,
      ),
      child: ZadWorldCard(
        key: const ValueKey<String>('family-chat-card'),
        onTap: onOpen,
        child: Row(
          children: <Widget>[
            Container(
              width: 56,
              height: 56,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: ZadWorldColors.family.withValues(alpha: 0.10),
              ),
              child: ZadArt.icon(ZadIconArt.chat, size: 36),
            ),
            const SizedBox(width: ZadSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    l.familyChatCardTitle,
                    style: ZadType.titleSmall.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    line,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: ZadType.bodyMedium.copyWith(
                      color: live ? ZadWorldColors.family : ZadColors.inkMuted,
                      fontWeight: live ? FontWeight.w700 : FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
            if (unread > 0) ...<Widget>[
              Container(
                key: const ValueKey<String>('family-chat-unread'),
                constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                padding: const EdgeInsets.symmetric(horizontal: 7),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: ZadWorldColors.family,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  unread > 99 ? '99+' : '$unread',
                  style: ZadType.labelMedium.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: ZadSpacing.xs),
            ],
            Icon(Icons.chevron_left_rounded, color: ZadColors.inkMuted),
          ],
        ),
      ),
    );
  }
}
