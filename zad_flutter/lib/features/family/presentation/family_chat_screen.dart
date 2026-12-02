/// The family chat as a page of its own: a slim header — back, the people who
/// are here (online first, a green dot on whoever is), the chat's name and
/// one live line («بيكتب…» or how many are online) — over the conversation
/// and its composer, which keep the whole height. Every extra (photo, poll,
/// request, task, SOS) sits behind the composer's one «+».
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/family/presentation/family_chat_extras.dart';
import 'package:zad/features/family/presentation/family_chat_tab.dart';
import 'package:zad/features/family/presentation/family_roster_widgets.dart';
import 'package:zad/features/family/presentation/family_stories.dart';
import 'package:zad/shared/family/application/family_chat_read.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/application/family_life_controller.dart';
import 'package:zad/shared/family/domain/family.dart';

/// Opens the chat page.
Future<void> showFamilyChat(BuildContext context) => Navigator.of(
  context,
).push<void>(MaterialPageRoute<void>(builder: (_) => const FamilyChatScreen()));

/// The page.
class FamilyChatScreen extends ConsumerWidget {
  /// Creates it.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(familyControllerProvider);
    // The family going away closes its chat.
    ref.listen<bool>(familyControllerProvider.select((v) => v.family != null), (
      _,
      inFamily,
    ) {
      if (!inFamily) Navigator.of(context).maybePop();
    });
    final family = view.family;
    final me = family?.me(view.userId);
    // While the page is open everything in it is read, new messages too.
    if (family != null && me != null) {
      void markRead() => unawaited(
        ref
            .read(familyChatReadProvider.notifier)
            .markRead(me.id, family.id, ref.read(nowProvider)()),
      );
      ref.listen<int>(
        familyLifeControllerProvider.select((v) => v.messages.length),
        (_, _) => markRead(),
      );
      WidgetsBinding.instance.addPostFrameCallback((_) => markRead());
    }
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[
              ZadWorldColors.tint(ZadWorldColors.family),
              ZadColors.canvasMid,
            ],
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: family == null || me == null
              ? const SizedBox.shrink()
              : Column(
                  children: <Widget>[
                    _Header(family: family),
                    Expanded(
                      child: FamilyChatTab(family: family, me: me),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _Header extends ConsumerWidget {
  const new({required this.family});

  final Family family;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final chat = ref.watch(familyLifeControllerProvider.select((v) => v.chat));
    final now = ref.read(nowProvider)();
    bool online(FamilyMember m) {
      final seen = chat.lastSeen[m.id];
      return seen != null && now.difference(seen) < kChatOnlineWindow;
    }

    final people = <FamilyMember>[
      ...family.members.where(online),
      ...family.members.where((m) => !online(m)),
    ].take(5).toList();
    final typing = <String>[
      for (final m in family.members)
        if (chat.typing.contains(m.id)) m.alias,
    ];
    final onlineCount = family.members.where(online).length;
    final line = typing.isNotEmpty
        ? l.familyChatCardTyping(typing.first)
        : onlineCount > 0
        ? l.familyChatOnlineCount(onlineCount)
        : null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        ZadSpacing.sm,
        ZadSpacing.xs,
        ZadSpacing.gutter,
        ZadSpacing.xs,
      ),
      child: Row(
        children: <Widget>[
          IconButton(
            onPressed: () => Navigator.of(context).maybePop(),
            tooltip: l.worldBack,
            icon: const Icon(Icons.arrow_back_ios_new_rounded),
            style: IconButton.styleFrom(
              minimumSize: const Size(44, 44),
              foregroundColor: ZadColors.ink,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  l.familyChatCardTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ZadType.titleLarge.copyWith(
                    color: ZadColors.ink,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                if (line != null)
                  Text(
                    line,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ZadType.labelLarge.copyWith(
                      color: ZadWorldColors.family,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(
            height: 40,
            width: people.isEmpty ? 0 : (people.length - 1) * 26.0 + 40,
            child: Stack(
              children: <Widget>[
                for (final (i, m) in people.indexed)
                  PositionedDirectional(
                    start: i * 26.0,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                      child: RosterAvatar(
                        member: rosterFromMember(m),
                        size: 36,
                        online: online(m) ? true : null,
                      ),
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
