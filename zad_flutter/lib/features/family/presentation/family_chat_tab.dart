/// Kotlin's family `ChatTab`: who is online, the conversation with its date
/// separators, the four bubble kinds (text, SOS, purchase request, poll), pin
/// and reactions, quick replies, and the action strip — SOS, a money request,
/// a poll, a task, a grocery — beside the composer.
library;

import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/components/zad_empty_state.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
import 'package:zad/core/design/tokens/zad_motion.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/family/presentation/family_art.dart';
import 'package:zad/features/family/presentation/family_chat_extras.dart';
import 'package:zad/features/family/presentation/family_chore_card.dart';
import 'package:zad/features/family/presentation/family_dialogs.dart';
import 'package:zad/features/family/presentation/family_follow.dart';
import 'package:zad/features/family/presentation/family_roster_widgets.dart';
import 'package:zad/shared/ads/presentation/ai_wait_ad.dart';
import 'package:zad/shared/family/application/family_life_controller.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/family/domain/family_chat_state.dart';
import 'package:zad/shared/family/domain/family_life.dart';
import 'package:zad/shared/worlds/application/world_views.dart';
import 'package:zad/shared/worlds/art/zad_art.dart';
import 'package:zad/shared/worlds/art/zad_art_kinds.dart';
import 'package:zad/shared/worlds/presentation/roster_avatar.dart';

/// The longest message a child can send.
const int kMinorMessageLimit = 1000;

/// The chat.
class FamilyChatTab extends ConsumerStatefulWidget {
  /// Creates the tab.
  const new({required this.family, required this.me, super.key});

  /// The family.
  final Family family;

  /// The signed-in member.
  final FamilyMember me;

  @override
  ConsumerState<FamilyChatTab> createState() => _FamilyChatTabState();
}

class _FamilyChatTabState extends ConsumerState<FamilyChatTab> {
  final Set<String> _seen = <String>{};
  final TextEditingController _text = TextEditingController();
  bool _quickReplies = false;
  String? _pickerFor;
  late final FamilyLifeController _life;

  @override
  void initState() {
    super.initState();
    _life = ref.read(familyLifeControllerProvider.notifier);
    _text.addListener(_onText);
    // While this tab is on screen the server's chat state is polled and
    // what arrived is marked read.
    _life.setChatVisible(visible: true);
  }

  void _onText() => _life.typingChanged(hasText: _text.text.trim().isNotEmpty);

  @override
  void dispose() {
    _text.removeListener(_onText);
    try {
      _life.setChatVisible(visible: false);
    } on Object {
      // The screen's provider went first; its timers went with it.
    }
    _text.dispose();
    super.dispose();
  }

  Future<void> _send([String? preset]) async {
    final text = preset ?? _text.text;
    if (text.trim().isEmpty) return;
    if (preset == null) _text.clear();
    setState(() => _quickReplies = false);
    await ref.read(familyLifeControllerProvider.notifier).send(text);
  }

  @override
  Widget build(BuildContext context) {
    final view = ref.watch(familyLifeControllerProvider);
    final now = ref.read(nowProvider)();
    final members = widget.family.members;
    final typingNames = <String>[
      for (final m in members)
        if (view.chat.typing.contains(m.id)) m.alias,
    ];
    final messages = view.messages.reversed.toList();
    // What was already on screen stays still; only an arrival moves.
    final fresh = _seen.isEmpty
        ? const <String>{}
        : <String>{
            for (final m in messages)
              if (!_seen.contains(m.id)) m.id,
          };
    _seen.addAll(messages.map((m) => m.id));

    return Column(
      children: <Widget>[
        const FamilyChatConsentStrip(),
        Expanded(
          child: messages.isEmpty && view.isLoading
              // Scrolls on a short screen: the header takes room.
              ? const Center(
                  child: SingleChildScrollView(
                    child: FamilyLoading(art: ZadIconArt.chat),
                  ),
                )
              : messages.isEmpty
              ? Center(
                  // Scrolls on a short screen: the header takes room.
                  child: SingleChildScrollView(
                    child: ZadEmptyState(
                      art: ZadArt.icon(ZadIconArt.chat, size: 64),
                      icon: ZadIcons.ask,
                      title: context.l10n.kidsNoMessagesYet,
                      message: context.l10n.famChatStartHint,
                      action: Wrap(
                        spacing: ZadSpacing.sm,
                        alignment: WrapAlignment.center,
                        children: <Widget>[
                          ActionChip(
                            avatar: const Icon(ZadIcons.chore, size: 16),
                            label: Text(context.l10n.famChatAddChores),
                            onPressed: () => unawaited(
                              showQuickTaskDialog(
                                context,
                                ref,
                                members,
                                widget.me,
                              ),
                            ),
                          ),
                          ActionChip(
                            avatar: const Icon(ZadIcons.shopping, size: 16),
                            label: Text(context.l10n.famChatRequestGroceries),
                            onPressed: () =>
                                unawaited(showQuickGroceryDialog(context, ref)),
                          ),
                          ActionChip(
                            avatar: const Icon(ZadIcons.assistant, size: 16),
                            label: Text(context.l10n.famChatAskZad),
                            onPressed: () => setState(() {
                              _text.text = '@Zad ';
                              _text.selection = TextSelection.collapsed(
                                offset: _text.text.length,
                              );
                            }),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              : ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.symmetric(
                    horizontal: ZadSpacing.lg,
                    vertical: ZadSpacing.lg,
                  ),
                  itemCount: messages.length + (view.isZadThinking ? 1 : 0),
                  itemBuilder: (_, row) {
                    // The list is reversed: row 0 is the bottom. While @Zad
                    // answers, the wait ad sits there, in the list, clear of
                    // the composer's buttons.
                    if (view.isZadThinking && row == 0) {
                      return const Padding(
                        padding: EdgeInsets.only(bottom: ZadSpacing.md),
                        child: ZadAiWaitAd(),
                      );
                    }
                    final i = view.isZadThinking ? row - 1 : row;
                    final msg = messages[i];
                    final day = _dayOf(msg.createdAt);
                    final olderDay = i + 1 < messages.length
                        ? _dayOf(messages[i + 1].createdAt)
                        : null;
                    return _MessageEnter(
                      key: ValueKey<String>(msg.id),
                      animate: fresh.contains(msg.id),
                      mine: msg.senderId == widget.me.id,
                      child: Column(
                        children: <Widget>[
                          if (day != null && day != olderDay)
                            _DateChip(day: day, now: now),
                          _MessageRow(
                            message: msg,
                            members: members,
                            me: widget.me,
                            receipt: view.chat.receipts[msg.id],
                            pickerOpen: _pickerFor == msg.id,
                            onTogglePicker: () => setState(
                              () => _pickerFor = _pickerFor == msg.id
                                  ? null
                                  : msg.id,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
        TypingLine(names: typingNames),
        _Composer(
          text: _text,
          quickReplies: _quickReplies,
          onToggleQuickReplies: () =>
              setState(() => _quickReplies = !_quickReplies),
          minor: widget.me.role == FamilyRole.child,
          onQuickReply: (r) => unawaited(_send(r)),
          onSend: () => unawaited(_send()),
          onSos: () => unawaited(confirmAndSendSos(context, ref)),
          onRequest: () => unawaited(showPurchaseRequestDialog(context, ref)),
          onPoll: () => unawaited(showPollDialog(context, ref)),
          onTask: () =>
              unawaited(showQuickTaskDialog(context, ref, members, widget.me)),
          onGrocery: () => unawaited(showQuickGroceryDialog(context, ref)),
          onPhoto: () => unawaited(pickAndSendPhoto(ref)),
          onFile: () => unawaited(pickAndSendFile(ref)),
        ),
      ],
    );
  }

  static DateTime? _dayOf(DateTime? at) {
    if (at == null) return null;
    final local = at.toLocal();
    return DateTime(local.year, local.month, local.day);
  }
}

/// A message that has just arrived rises into place; one I just sent slides
/// in from my side and settles. Nothing moves under reduced motion.
class _MessageEnter extends StatelessWidget {
  const new({
    required this.animate,
    required this.mine,
    required this.child,
    super.key,
  });

  final bool animate;
  final bool mine;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final still = !animate || MediaQuery.disableAnimationsOf(context);
    final side = Directionality.of(context) == TextDirection.rtl ? -1.0 : 1.0;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: still ? 1 : 0, end: 1),
      duration: mine ? ZadDuration.quick : ZadDuration.enter,
      curve: ZadCurves.standard,
      builder: (_, value, c) => Opacity(
        opacity: value,
        child: mine
            ? Transform.translate(
                offset: Offset((1 - value) * 24 * side, 0),
                child: Transform.scale(
                  scale: 0.92 + 0.08 * value,
                  alignment: AlignmentDirectional.centerEnd,
                  child: c,
                ),
              )
            : Transform.translate(
                offset: Offset(0, (1 - value) * 16),
                child: c,
              ),
      ),
      child: child,
    );
  }
}

class _DateChip extends StatelessWidget {
  const new({required this.day, required this.now});

  final DateTime day;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final today = DateTime(now.year, now.month, now.day);
    final label = day == today
        ? context.l10n.dayToday
        : day == today.subtract(const Duration(days: 1))
        ? context.l10n.dayYesterday
        : '${day.year}/${day.month.toString().padLeft(2, '0')}/'
              '${day.day.toString().padLeft(2, '0')}';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: ZadSpacing.sm),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: ZadSpacing.md,
          vertical: ZadSpacing.xs,
        ),
        decoration: BoxDecoration(
          color: ZadColors.ink.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          label,
          style: ZadType.labelSmall.copyWith(color: ZadColors.inkMuted),
        ),
      ),
    );
  }
}

String _share(int count, int total) =>
    '$count (${(count * 100 / total).round()}%)';

String _time(DateTime? at) {
  if (at == null) return '';
  final l = at.toLocal();
  return '${l.hour.toString().padLeft(2, '0')}:'
      '${l.minute.toString().padLeft(2, '0')}';
}

class _MessageRow extends ConsumerWidget {
  const new({
    required this.message,
    required this.members,
    required this.me,
    required this.receipt,
    required this.pickerOpen,
    required this.onTogglePicker,
  });

  final FamilyMessage message;
  final List<FamilyMember> members;
  final FamilyMember me;
  final MessageReceipt? receipt;
  final bool pickerOpen;
  final VoidCallback onTogglePicker;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isMe = message.senderId == me.id;
    final isAi = message.isFromZad;
    final sender = members.where((m) => m.id == message.senderId).firstOrNull;
    final alias = sender?.alias ?? 'Zad AI';
    final bubble = switch (message.type) {
      FamilyMessageType.sos => _SosBubble(
        message: message,
        alias: alias,
        me: me,
        members: members,
      ),
      FamilyMessageType.purchaseRequest => _RequestBubble(
        message: message,
        alias: alias,
        canDecide: me.role == FamilyRole.admin && !isMe,
      ),
      FamilyMessageType.poll => _PollBubble(
        message: message,
        alias: isAi ? context.l10n.appTitle : alias,
        myId: me.id,
        canClose: isMe || me.role == FamilyRole.admin,
      ),
      FamilyMessageType.choreAssign => ChoreAssignCard(
        message: message,
        me: me,
        members: members,
      ),
      FamilyMessageType.image || FamilyMessageType.file => _AttachmentMessage(
        message: message,
        alias: alias,
        isMe: isMe,
        receipt: receipt,
        members: members,
      ),
      FamilyMessageType.text => _TextBubble(
        message: message,
        alias: alias,
        isMe: isMe,
        isAi: isAi,
        minor: me.role == FamilyRole.child,
        receipt: receipt,
        members: members,
        pickerOpen: pickerOpen,
        onTogglePicker: onTogglePicker,
      ),
    };
    final reactions = message.reactionCounts;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Column(
        crossAxisAlignment: isMe
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            mainAxisAlignment: isMe
                ? MainAxisAlignment.end
                : MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (!isMe && !isAi) ...<Widget>[
                if (sender case final from?)
                  RosterAvatar(
                    member: familyFace(
                      from,
                      ref.watch(familyRosterProvider).value?.byId(from.id),
                    ),
                    size: 32,
                  )
                else
                  // Someone who has left the family: no face to show.
                  const SizedBox(width: 32),
                const SizedBox(width: ZadSpacing.sm),
              ],
              Flexible(child: bubble),
            ],
          ),
          if (reactions.isNotEmpty)
            Padding(
              padding: EdgeInsetsDirectional.only(start: isMe ? 0 : 40),
              child: Wrap(
                spacing: ZadSpacing.xs,
                children: <Widget>[
                  for (final (emoji, count) in reactions)
                    InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => unawaited(
                        ref
                            .read(familyLifeControllerProvider.notifier)
                            .react(message, emoji),
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: ZadColors.surfaceVariant,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text('$emoji $count', style: ZadType.labelSmall),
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

/// A picture or file in the chat, with the same time and ticks as text.
class _AttachmentMessage extends StatelessWidget {
  const new({
    required this.message,
    required this.alias,
    required this.isMe,
    required this.receipt,
    required this.members,
  });

  final FamilyMessage message;
  final String alias;
  final bool isMe;
  final MessageReceipt? receipt;
  final List<FamilyMember> members;

  @override
  Widget build(BuildContext context) {
    final attachment = message.attachment;
    final fg = isMe ? Colors.white : ZadColors.ink;
    final muted = isMe
        ? Colors.white.withValues(alpha: 0.7)
        : ZadColors.inkMuted;
    return FractionallySizedBox(
      widthFactor: 0.8,
      alignment: isMe
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: Align(
        alignment: isMe
            ? AlignmentDirectional.centerEnd
            : AlignmentDirectional.centerStart,
        child: Container(
          padding: const EdgeInsets.all(ZadSpacing.sm),
          decoration: BoxDecoration(
            gradient: isMe ? ZadColors.hero : null,
            color: isMe ? null : ZadColors.surfaceVariant,
            borderRadius: BorderRadius.circular(ZadRadii.cardLarge),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (!isMe)
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Text(
                    alias,
                    style: ZadType.labelSmall.copyWith(
                      fontWeight: FontWeight.w700,
                      color: ZadColors.inkMuted,
                    ),
                  ),
                ),
              if (attachment != null)
                AttachmentBubble(
                  attachment: attachment,
                  isImage: message.type == FamilyMessageType.image,
                  foreground: fg,
                )
              else
                Text(
                  message.message,
                  style: ZadType.bodyMedium.copyWith(color: fg),
                ),
              const SizedBox(height: 3),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    _time(message.createdAt),
                    style: ZadType.labelSmall.copyWith(
                      fontSize: 9,
                      color: muted,
                    ),
                  ),
                  if (isMe) ...<Widget>[
                    const SizedBox(width: 3),
                    ChatTicks(receipt: receipt, color: muted, members: members),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TextBubble extends ConsumerWidget {
  const new({
    required this.message,
    required this.alias,
    required this.isMe,
    required this.isAi,
    required this.minor,
    required this.receipt,
    required this.members,
    required this.pickerOpen,
    required this.onTogglePicker,
  });

  final FamilyMessage message;
  final String alias;
  final bool isMe;
  final bool isAi;
  final MessageReceipt? receipt;
  final List<FamilyMember> members;

  /// A child cannot pin (the server refuses it too).
  final bool minor;
  final bool pickerOpen;
  final VoidCallback onTogglePicker;

  static const List<String> _emojis = <String>[
    '👍',
    '❤️',
    '😂',
    '😮',
    '😢',
    '🙏',
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(familyLifeControllerProvider.notifier);
    final fg = isMe ? Colors.white : ZadColors.ink;
    final muted = isMe
        ? Colors.white.withValues(alpha: 0.7)
        : ZadColors.inkMuted;
    return FractionallySizedBox(
      widthFactor: 0.8,
      alignment: isMe
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: Column(
        crossAxisAlignment: isMe
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(ZadSpacing.md),
            decoration: BoxDecoration(
              gradient: isMe ? ZadColors.hero : null,
              color: isMe
                  ? null
                  : isAi
                  ? ZadColors.mint100.withValues(alpha: 0.8)
                  : ZadColors.surfaceVariant,
              borderRadius: BorderRadiusDirectional.only(
                topStart: const Radius.circular(ZadRadii.cardLarge),
                topEnd: const Radius.circular(ZadRadii.cardLarge),
                bottomStart: Radius.circular(
                  isMe ? ZadRadii.cardLarge : ZadSpacing.xs,
                ),
                bottomEnd: Radius.circular(
                  isMe ? ZadSpacing.xs : ZadRadii.cardLarge,
                ),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (!isMe)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      if (isAi) ...<Widget>[
                        const Icon(
                          ZadIcons.assistant,
                          size: 11,
                          color: ZadWorldColors.family,
                        ),
                        const SizedBox(width: 3),
                      ],
                      Text(
                        alias,
                        style: ZadType.labelSmall.copyWith(
                          fontWeight: FontWeight.w700,
                          color: isAi
                              ? ZadWorldColors.family
                              : ZadColors.inkMuted,
                        ),
                      ),
                      if (message.isPinned) ...<Widget>[
                        const SizedBox(width: ZadSpacing.xs),
                        Icon(ZadIcons.pin, size: 12, color: muted),
                      ],
                    ],
                  )
                else if (message.isPinned)
                  Icon(ZadIcons.pin, size: 12, color: muted),
                if (message.voiceUrl != null)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(ZadIcons.play, size: 20, color: fg),
                      const SizedBox(width: ZadSpacing.sm),
                      Text(
                        context.l10n.heldKindVoice,
                        style: ZadType.bodySmall.copyWith(color: fg),
                      ),
                    ],
                  )
                else
                  Text(
                    message.message,
                    style: ZadType.bodyMedium.copyWith(color: fg),
                  ),
                const SizedBox(height: 3),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      _time(message.createdAt),
                      style: ZadType.labelSmall.copyWith(
                        fontSize: 9,
                        color: muted,
                      ),
                    ),
                    if (isMe) ...<Widget>[
                      const SizedBox(width: 3),
                      ChatTicks(
                        receipt: receipt,
                        color: muted,
                        members: members,
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (!minor)
                IconButton(
                  tooltip: message.isPinned
                      ? context.l10n.famUnpin
                      : context.l10n.famPin,
                  visualDensity: VisualDensity.compact,
                  onPressed: () => unawaited(controller.togglePin(message)),
                  icon: Icon(
                    ZadIcons.pin,
                    size: 14,
                    color: message.isPinned
                        ? ZadWorldColors.family
                        : ZadColors.inkMuted.withValues(alpha: 0.5),
                  ),
                ),
              IconButton(
                tooltip: context.l10n.famReact,
                visualDensity: VisualDensity.compact,
                onPressed: onTogglePicker,
                icon: Icon(
                  ZadIcons.react,
                  size: 14,
                  color: ZadColors.inkMuted.withValues(alpha: 0.5),
                ),
              ),
            ],
          ),
          if (pickerOpen)
            Wrap(
              spacing: ZadSpacing.xs,
              children: <Widget>[
                for (final e in _emojis)
                  InkResponse(
                    radius: 18,
                    onTap: () {
                      unawaited(controller.react(message, e));
                      onTogglePicker();
                    },
                    child: CircleAvatar(
                      radius: 16,
                      backgroundColor: ZadColors.surface,
                      child: Text(e, style: const TextStyle(fontSize: 14)),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _SosBubble extends ConsumerWidget {
  const new({
    required this.message,
    required this.alias,
    required this.me,
    required this.members,
  });

  final FamilyMessage message;
  final String alias;
  final FamilyMember me;
  final List<FamilyMember> members;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ackedBy = ref.watch(
      familyLifeControllerProvider.select((v) => v.sosAcks[message.id]),
    );
    final at = message.createdAt;
    // Another adult, while the call is still recent; the server checks again.
    final canAck =
        ackedBy == null &&
        message.senderId != me.id &&
        me.role != FamilyRole.child &&
        at != null &&
        ref.read(nowProvider)().difference(at) < const Duration(hours: 2);
    return FractionallySizedBox(
      widthFactor: 0.9,
      alignment: AlignmentDirectional.centerStart,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: ZadColors.terracottaRust.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: ZadColors.terracottaRust.withValues(alpha: 0.3),
          ),
        ),
        child: Row(
          children: <Widget>[
            CircleAvatar(
              radius: 20,
              backgroundColor: ZadColors.terracottaRust,
              child: const Icon(ZadIcons.sos, color: Colors.white, size: 20),
            ),
            const SizedBox(width: ZadSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    context.l10n.famEmergencyFrom(alias),
                    style: ZadType.titleSmall.copyWith(
                      color: ZadColors.terracottaRust,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(message.message, style: ZadType.bodyMedium),
                  const SizedBox(height: ZadSpacing.xs),
                  Text(
                    _time(message.createdAt),
                    style: ZadType.labelSmall.copyWith(
                      color: ZadColors.inkMuted,
                    ),
                  ),
                  if (canAck)
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: ZadColors.terracottaRust,
                        minimumSize: const Size(44, 44),
                      ),
                      onPressed: () => unawaited(
                        ref
                            .read(familyLifeControllerProvider.notifier)
                            .ackSos(message),
                      ),
                      child: Text(context.l10n.familyChatSosAck),
                    ),
                  if (ackedBy != null)
                    Text(
                      context.l10n.familyChatSosAcked(
                        members
                                .where((m) => m.userId == ackedBy)
                                .firstOrNull
                                ?.alias ??
                            '',
                      ),
                      style: ZadType.labelMedium,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RequestBubble extends ConsumerWidget {
  const new({
    required this.message,
    required this.alias,
    required this.canDecide,
  });

  final FamilyMessage message;
  final String alias;
  final bool canDecide;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = message.requestStatus;
    final controller = ref.read(familyLifeControllerProvider.notifier);
    return FractionallySizedBox(
      widthFactor: 0.9,
      alignment: AlignmentDirectional.centerStart,
      child: Container(
        padding: const EdgeInsets.all(ZadSpacing.lg),
        decoration: BoxDecoration(
          color: ZadColors.surface.withValues(alpha: 0.9),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: ZadWorldColors.family),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Icon(ZadIcons.shopping, color: ZadWorldColors.family),
                const SizedBox(width: ZadSpacing.sm),
                Expanded(
                  child: Text(
                    context.l10n.famPurchaseFrom(alias),
                    style: ZadType.titleSmall.copyWith(
                      color: ZadWorldColors.family,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: ZadSpacing.sm),
            Text(message.message, style: ZadType.bodyMedium),
            if (status == RequestStatus.pending && canDecide) ...<Widget>[
              const SizedBox(height: ZadSpacing.md),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: <Widget>[
                  FilledButton(
                    // The theme's buttons are full width; in a row that is
                    // an unbounded width.
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 44),
                    ),
                    onPressed: () {
                      unawaited(HapticFeedback.heavyImpact());
                      unawaited(controller.decide(message, approve: true));
                    },
                    child: Text(context.l10n.famApproveAndDeduct),
                  ),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 44),
                      foregroundColor: ZadColors.terracottaRust,
                    ),
                    onPressed: () {
                      unawaited(HapticFeedback.selectionClick());
                      unawaited(controller.decide(message, approve: false));
                    },
                    child: Text(context.l10n.familyJoinReqReject),
                  ),
                ],
              ),
            ] else if (status == RequestStatus.approved) ...<Widget>[
              const SizedBox(height: ZadSpacing.sm),
              _Status(
                icon: ZadIcons.selected,
                text: context.l10n.famApproved,
                color: ZadWorldColors.family,
              ),
            ] else if (status == RequestStatus.rejected) ...<Widget>[
              const SizedBox(height: ZadSpacing.sm),
              _Status(
                icon: ZadIcons.rejected,
                text: context.l10n.famRejected,
                color: ZadColors.terracottaRust,
              ),
            ],
            const SizedBox(height: 6),
            Text(
              _time(message.createdAt),
              style: ZadType.labelSmall.copyWith(color: ZadColors.inkMuted),
            ),
          ],
        ),
      ),
    );
  }
}

class _Status extends StatelessWidget {
  const new({required this.icon, required this.text, required this.color});

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      Icon(icon, size: 16, color: color),
      const SizedBox(width: ZadSpacing.xs),
      Text(text, style: ZadType.labelMedium.copyWith(color: color)),
    ],
  );
}

class _PollBubble extends ConsumerWidget {
  const new({
    required this.message,
    required this.alias,
    required this.myId,
    required this.canClose,
  });

  final FamilyMessage message;
  final String alias;
  final String myId;

  /// The poll's creator or an admin (the server checks it again).
  final bool canClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final options = message.pollOptions;
    final votes = message.pollVotes;
    final total = votes.length;
    final mine = votes[myId];
    final closed = message.pollClosed;
    final winner = message.pollWinner;
    final closesAt = message.pollClosesAt;
    return FractionallySizedBox(
      widthFactor: 0.9,
      alignment: AlignmentDirectional.centerStart,
      child: Container(
        padding: const EdgeInsets.all(ZadSpacing.lg),
        decoration: BoxDecoration(
          color: ZadColors.surfaceVariant,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: ZadColors.mustardOchre),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(ZadIcons.poll, color: ZadColors.mustardOchre),
                const SizedBox(width: ZadSpacing.sm),
                Text(
                  context.l10n.famVoteFrom(alias),
                  style: ZadType.titleSmall.copyWith(
                    color: ZadColors.mustardOchre,
                  ),
                ),
              ],
            ),
            const SizedBox(height: ZadSpacing.sm),
            Text(message.pollQuestion, style: ZadType.titleSmall),
            const SizedBox(height: ZadSpacing.sm),
            for (final (i, option) in options.indexed) ...<Widget>[
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: closed
                    ? null
                    : () => unawaited(
                        ref
                            .read(familyLifeControllerProvider.notifier)
                            .vote(message, i),
                      ),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: ZadSpacing.md,
                    vertical: 18,
                  ),
                  decoration: BoxDecoration(
                    color: mine == i
                        ? ZadColors.mustardOchre.withValues(alpha: 0.15)
                        : ZadColors.surface,
                    borderRadius: BorderRadius.circular(8),
                    border: mine == i
                        ? Border.all(color: ZadColors.mustardOchre, width: 1.5)
                        : null,
                  ),
                  child: Row(
                    children: <Widget>[
                      if (closed && winner == i) ...<Widget>[
                        Icon(
                          ZadIcons.admin,
                          size: 16,
                          color: ZadColors.mustardOchre,
                        ),
                        const SizedBox(width: 6),
                      ] else if (mine == i) ...<Widget>[
                        Icon(
                          ZadIcons.selected,
                          size: 16,
                          color: ZadColors.mustardOchre,
                        ),
                        const SizedBox(width: 6),
                      ],
                      Expanded(
                        child: Text(
                          '${i + 1}. $option',
                          style: ZadType.bodyMedium,
                        ),
                      ),
                      if (total > 0)
                        Text(
                          _share(
                            votes.values.where((v) => v == i).length,
                            total,
                          ),
                          style: ZadType.labelSmall.copyWith(
                            color: mine == i
                                ? ZadColors.mustardOchre
                                : ZadColors.inkMuted,
                            fontWeight: mine == i
                                ? FontWeight.w700
                                : FontWeight.w400,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: ZadSpacing.xs),
            ],
            if (closed) ...<Widget>[
              const SizedBox(height: ZadSpacing.xs),
              Text(
                _pollOutcome(context.l10n, message, winner, options),
                style: ZadType.labelMedium.copyWith(
                  color: ZadColors.mustardOchre,
                ),
              ),
            ],
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    closed || closesAt == null
                        ? _time(message.createdAt)
                        : context.l10n.famPollCloses(
                            _time(message.createdAt),
                            _closesIn(
                              context.l10n,
                              closesAt,
                              ref.read(nowProvider)(),
                            ),
                          ),
                    style: ZadType.labelSmall.copyWith(
                      color: ZadColors.inkMuted,
                    ),
                  ),
                ),
                if (canClose && !closed)
                  TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(44, 44),
                    ),
                    onPressed: () => unawaited(
                      ref
                          .read(familyLifeControllerProvider.notifier)
                          .closePoll(message),
                    ),
                    child: Text(context.l10n.famClosePoll),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The closed poll's line: the winner and whether the adults agreed, a tie,
/// or nobody voted.
String _pollOutcome(
  ZadL10n l,
  FamilyMessage poll,
  int? winner,
  List<String> options,
) {
  if (poll.pollVotes.isEmpty) return l.famPollNoVotes;
  if (winner == null || winner >= options.length) {
    return l.famPollTie;
  }
  return poll.pollConsensus
      ? l.famPollAdultsAgreed(options[winner])
      : l.famPollMajority(options[winner]);
}

/// How long until the poll closes, roughly.
String _closesIn(ZadL10n l, DateTime closesAt, DateTime now) {
  final left = closesAt.difference(now);
  if (left.inMinutes < 60) return l.famClosesInHour;
  if (left.inHours < 24) return l.famClosesInHours(left.inHours);
  final days = (left.inHours / 24).round();
  return days == 1 ? l.famClosesTomorrow : l.famClosesInDays(days);
}

class _Composer extends StatelessWidget {
  const new({
    required this.text,
    required this.quickReplies,
    required this.minor,
    required this.onToggleQuickReplies,
    required this.onQuickReply,
    required this.onSend,
    required this.onSos,
    required this.onRequest,
    required this.onPoll,
    required this.onTask,
    required this.onGrocery,
    required this.onPhoto,
    required this.onFile,
  });

  final TextEditingController text;
  final bool quickReplies;

  /// A child: no poll, and a message stops at [kMinorMessageLimit] (the server
  /// checks it again).
  final bool minor;
  final VoidCallback onToggleQuickReplies;
  final ValueChanged<String> onQuickReply;
  final VoidCallback onSend;
  final VoidCallback onSos;
  final VoidCallback onRequest;
  final VoidCallback onPoll;
  final VoidCallback onTask;
  final VoidCallback onGrocery;
  final VoidCallback onPhoto;
  final VoidCallback onFile;

  void _showTools(BuildContext context) {
    final l = context.l10n;
    unawaited(
      showCupertinoModalPopup<void>(
        context: context,
        builder: (sheet) {
          Widget tool(
            IconData icon,
            String label,
            VoidCallback run, {
            bool urgent = false,
          }) {
            final color = urgent
                ? ZadColors.terracottaRust
                : ZadWorldColors.family;
            return CupertinoActionSheetAction(
              isDestructiveAction: urgent,
              onPressed: () {
                Navigator.of(sheet).pop();
                run();
              },
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Icon(icon, size: 20, color: color),
                  const SizedBox(width: ZadSpacing.sm),
                  Text(label, style: ZadType.bodyLarge.copyWith(color: color)),
                ],
              ),
            );
          }

          return CupertinoActionSheet(
            actions: <Widget>[
              tool(
                ZadIcons.ask,
                l.familyChatQuickReplies,
                onToggleQuickReplies,
              ),
              tool(Icons.photo_outlined, l.familyChatPhoto, onPhoto),
              tool(Icons.attach_file, l.familyChatFile, onFile),
              tool(ZadIcons.shopping, l.familyChatRequest, onRequest),
              if (!minor) tool(ZadIcons.poll, l.familyChatPoll, onPoll),
              tool(ZadIcons.chore, l.familyChatTask, onTask),
              tool(ZadIcons.inventory, l.familyChatGrocery, onGrocery),
              tool(ZadIcons.sos, l.familyChatSos, onSos, urgent: true),
            ],
            cancelButton: CupertinoActionSheetAction(
              onPressed: () => Navigator.of(sheet).pop(),
              child: Text(
                l.commonCancel,
                style: ZadType.bodyLarge.copyWith(color: ZadColors.ink),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Material(
    color: ZadColors.surface.withValues(alpha: 0.95),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: ZadSpacing.md,
          vertical: ZadSpacing.sm,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (quickReplies)
              SizedBox(
                height: 40,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: <Widget>[
                    for (final (art, reply) in familyQuickReplies(context.l10n))
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 6),
                        child: ActionChip(
                          avatar: ZadArt.icon(art, size: 18),
                          label: Text(reply),
                          backgroundColor: ZadColors.mint100.withValues(
                            alpha: 0.6,
                          ),
                          shape: const StadiumBorder(),
                          onPressed: () => onQuickReply(reply),
                        ),
                      ),
                  ],
                ),
              ),
            Row(
              children: <Widget>[
                // One door to the tools, named inside: five icons in a strip
                // you had to drag read as nothing there (owner, 2026-11-09).
                IconButton(
                  tooltip: context.l10n.familyChatTools,
                  onPressed: () => _showTools(context),
                  icon: const Icon(ZadIcons.add, color: ZadWorldColors.family),
                ),
                Expanded(
                  child: Container(
                    padding: const EdgeInsetsDirectional.only(
                      start: ZadSpacing.md,
                    ),
                    decoration: BoxDecoration(
                      color: ZadColors.surfaceLow,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: ZadColors.outline),
                    ),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: TextField(
                            controller: text,
                            inputFormatters: minor
                                ? <TextInputFormatter>[
                                    LengthLimitingTextInputFormatter(
                                      kMinorMessageLimit,
                                    ),
                                  ]
                                : null,
                            minLines: 1,
                            maxLines: 4,
                            textInputAction: TextInputAction.send,
                            onSubmitted: (_) => onSend(),
                            decoration: InputDecoration(
                              hintText: context.l10n.famComposerHint,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              filled: false,
                              isDense: true,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: context.l10n.commonSend,
                          onPressed: onSend,
                          icon: const CircleAvatar(
                            radius: 18,
                            backgroundColor: ZadWorldColors.family,
                            child: Icon(
                              ZadIcons.send,
                              color: Colors.white,
                              size: 16,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
