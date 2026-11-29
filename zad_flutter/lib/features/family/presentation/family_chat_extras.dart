/// The chat's WhatsApp-style extras: delivery ticks, «بيكتب…», who was seen
/// when, and picture / file messages. All of it draws what the server decided
/// (`zad_family_chat_state`); nothing here guesses a read or an «online».
library;

import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
import 'package:zad/core/design/tokens/zad_motion.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/family/application/family_life_controller.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/family/domain/family_chat_state.dart';

/// Seen within this window = «متصل دلوقتي» (the roster's window).
const Duration kChatOnlineWindow = Duration(minutes: 2);

/// The content types the `family-chat` bucket accepts, by extension.
const Map<String, String> kChatMimeByExtension = <String, String>{
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.png': 'image/png',
  '.webp': 'image/webp',
  '.pdf': 'application/pdf',
  '.txt': 'text/plain',
  '.doc': 'application/msword',
  '.docx':
      'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  '.xls': 'application/vnd.ms-excel',
  '.xlsx': 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
};

/// The content type for a file name, or null when the bucket would refuse it.
String? chatMimeFor(String name) {
  final dot = name.lastIndexOf('.');
  if (dot < 0) return null;
  return kChatMimeByExtension[name.substring(dot).toLowerCase()];
}

/// Picks a picture and sends it. Returns false when nothing was sent.
Future<bool> pickAndSendPhoto(WidgetRef ref) async {
  final XFile? file;
  try {
    file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 85,
    );
  } on Object {
    return false;
  }
  if (file == null) return false;
  final name = file.name.isEmpty ? 'photo.jpg' : file.name;
  final mime = chatMimeFor(name) ?? 'image/jpeg';
  final bytes = await file.readAsBytes();
  final sent = await ref
      .read(familyLifeControllerProvider.notifier)
      .sendAttachment(
        bytes: bytes,
        name: chatMimeFor(name) == null ? '$name.jpg' : name,
        mime: mime,
        image: true,
      );
  return sent;
}

/// Picks a document and sends it. Returns false when nothing was sent.
Future<bool> pickAndSendFile(WidgetRef ref) async {
  final PlatformFile? file;
  try {
    file = await FilePicker.pickFile();
  } on Object {
    return false;
  }
  if (file == null) return false;
  final mime = chatMimeFor(file.name);
  if (mime == null) {
    ref
        .read(familyLifeControllerProvider.notifier)
        .showNotice(zadL10nArabic.familyChatAttachFailed);
    return false;
  }
  final bytes = await file.xFile.readAsBytes();
  final sent = await ref
      .read(familyLifeControllerProvider.notifier)
      .sendAttachment(
        bytes: bytes,
        name: file.name,
        mime: mime,
        image: mime.startsWith('image/'),
      );
  return sent;
}

/// Delivery ticks under one of my messages; tap for who got and read it.
/// The tick change cross-fades (instantly under reduced motion).
class ChatTicks extends StatelessWidget {
  /// Creates the ticks.
  const new({
    required this.receipt,
    required this.color,
    required this.members,
    super.key,
  });

  /// The server's receipt for the message; null until the first poll answers.
  final MessageReceipt? receipt;

  /// The bubble's muted colour.
  final Color color;

  /// The family, to name readers.
  final List<FamilyMember> members;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final ticks = receipt?.ticks ?? ReceiptTicks.sent;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final label = switch (ticks) {
      ReceiptTicks.sent => l.familyChatTickSent,
      ReceiptTicks.delivered => l.familyChatTickDelivered,
      ReceiptTicks.read => l.familyChatTickRead,
    };
    final icon = ticks == ReceiptTicks.sent ? Icons.done : ZadIcons.markAllRead;
    final tint = ticks == ReceiptTicks.read ? ZadColors.mint100 : color;
    return Semantics(
      label: label,
      button: receipt != null,
      child: InkResponse(
        key: const ValueKey<String>('chat-ticks'),
        radius: 18,
        onTap: receipt == null
            ? null
            : () => unawaited(showReceiptsSheet(context, receipt!, members)),
        child: AnimatedSwitcher(
          duration: reduced ? Duration.zero : ZadDuration.quick,
          child: Icon(
            icon,
            key: ValueKey<ReceiptTicks>(ticks),
            size: 13,
            color: tint,
          ),
        ),
      ),
    );
  }
}

/// Who got and who read one of my messages.
Future<void> showReceiptsSheet(
  BuildContext context,
  MessageReceipt receipt,
  List<FamilyMember> members,
) {
  final l = context.l10n;
  String nameOf(String id) =>
      members.where((m) => m.id == id).firstOrNull?.alias ?? '—';
  final read = <MessageReader>[
    for (final r in receipt.readers)
      if (r.readAt != null) r,
  ];
  final delivered = <MessageReader>[
    for (final r in receipt.readers)
      if (r.readAt == null) r,
  ];
  return showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    builder: (_) => Padding(
      padding: const EdgeInsets.all(ZadSpacing.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(l.familyChatReceiptsTitle, style: ZadType.titleMedium),
          const SizedBox(height: ZadSpacing.md),
          if (receipt.readers.isEmpty)
            Text(
              l.familyChatReceiptNobody,
              style: ZadType.bodyMedium.copyWith(color: ZadColors.inkMuted),
            ),
          if (read.isNotEmpty) ...<Widget>[
            Text(l.familyChatReceiptRead, style: ZadType.labelLarge),
            for (final r in read)
              ListTile(
                dense: true,
                minVerticalPadding: 12,
                leading: const Icon(
                  ZadIcons.markAllRead,
                  size: 18,
                  color: ZadWorldColors.family,
                ),
                title: Text(nameOf(r.memberId)),
              ),
          ],
          if (delivered.isNotEmpty) ...<Widget>[
            Text(l.familyChatReceiptDelivered, style: ZadType.labelLarge),
            for (final r in delivered)
              ListTile(
                dense: true,
                minVerticalPadding: 12,
                leading: Icon(
                  ZadIcons.markAllRead,
                  size: 18,
                  color: ZadColors.inkMuted,
                ),
                title: Text(nameOf(r.memberId)),
              ),
          ],
        ],
      ),
    ),
  );
}

/// «فلان بيكتب…» with three dots that breathe (still under reduced motion).
class TypingLine extends StatefulWidget {
  /// Creates the line.
  const new({required this.names, super.key});

  /// Who is typing; empty = nothing shown.
  final List<String> names;

  @override
  State<TypingLine> createState() => _TypingLineState();
}

class _TypingLineState extends State<TypingLine>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    if (widget.names.isNotEmpty && !reduced) {
      if (!_c.isAnimating) _c.repeat();
    } else {
      _c.stop();
    }
    final l = context.l10n;
    final text = widget.names.isEmpty
        ? ''
        : widget.names.length == 1
        ? l.familyChatTypingOne(widget.names.first)
        : l.familyChatTypingMany(widget.names.length);
    return AnimatedSize(
      duration: reduced ? Duration.zero : ZadDuration.quick,
      curve: ZadCurves.standard,
      alignment: AlignmentDirectional.centerStart,
      child: widget.names.isEmpty
          ? const SizedBox(width: double.infinity)
          : Padding(
              key: const ValueKey<String>('typing-line'),
              padding: const EdgeInsets.symmetric(
                horizontal: ZadSpacing.lg,
                vertical: ZadSpacing.xs,
              ),
              child: Row(
                children: <Widget>[
                  AnimatedBuilder(
                    animation: _c,
                    builder: (_, _) => Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        for (var i = 0; i < 3; i++)
                          Container(
                            width: 5,
                            height: 5,
                            margin: const EdgeInsetsDirectional.only(end: 3),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: ZadWorldColors.family.withValues(
                                alpha: reduced
                                    ? 0.7
                                    : 0.3 +
                                          0.7 *
                                              (((_c.value * 3 - i) % 3) < 1
                                                  ? 1 - ((_c.value * 3 - i) % 3)
                                                  : 0),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: ZadSpacing.xs),
                  Flexible(
                    child: Text(
                      text,
                      style: ZadType.labelSmall.copyWith(
                        color: ZadColors.inkMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

/// «متصل دلوقتي» / «آخر ظهور …» for [seen].
String chatLastSeenText(DateTime seen, DateTime now, ZadL10n l) {
  final d = now.difference(seen);
  if (d < kChatOnlineWindow) return l.wsOnlineNow;
  final ago = d.inMinutes < 60
      ? l.wsAgoMinutes(d.inMinutes)
      : d.inHours < 24
      ? l.wsAgoHours(d.inHours)
      : l.wsAgoDays(d.inDays);
  return l.wsLastSeen(ago);
}

/// Who the server lets me see, online first: a green dot, or «آخر ظهور …».
/// A member the server answers null for (a child to a non-guardian, an adult
/// who did not consent) is not drawn at all.
class ChatPresenceStrip extends StatelessWidget {
  /// Creates the strip.
  const new({
    required this.members,
    required this.lastSeen,
    required this.now,
    super.key,
  });

  /// The family.
  final List<FamilyMember> members;

  /// The server's presence by member id.
  final Map<String, DateTime?> lastSeen;

  /// The current time.
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final shown = <(FamilyMember, DateTime)>[
      for (final m in members)
        if (lastSeen[m.id] != null) (m, lastSeen[m.id]!),
    ]..sort((a, b) => b.$2.compareTo(a.$2));
    if (shown.isEmpty) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      color: ZadWorldColors.family.withValues(alpha: 0.05),
      padding: const EdgeInsets.symmetric(
        horizontal: ZadSpacing.lg,
        vertical: 6,
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: <Widget>[
            for (final (m, seen) in shown) ...<Widget>[
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: now.difference(seen) < kChatOnlineWindow
                      ? ZadColors.green600
                      : ZadColors.inkMuted.withValues(alpha: 0.4),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: ZadSpacing.xs),
              Text(
                '${m.alias} · ${chatLastSeenText(seen, now, l)}',
                style: ZadType.labelSmall.copyWith(color: ZadColors.inkMuted),
              ),
              const SizedBox(width: ZadSpacing.md),
            ],
          ],
        ),
      ),
    );
  }
}

/// An image or file message: a picture inline (tap to enlarge), or a file row
/// (tap to open). The address is a signed link fetched when the bubble is
/// drawn; the file itself stays in the family's private bucket.
class AttachmentBubble extends ConsumerStatefulWidget {
  /// Creates the bubble.
  const new({
    required this.attachment,
    required this.isImage,
    required this.foreground,
    super.key,
  });

  /// What was attached.
  final ChatAttachment attachment;

  /// Whether to draw it as a picture.
  final bool isImage;

  /// The text colour of the bubble.
  final Color foreground;

  @override
  ConsumerState<AttachmentBubble> createState() => _AttachmentBubbleState();
}

class _AttachmentBubbleState extends ConsumerState<AttachmentBubble> {
  late final Future<String?> _url = ref
      .read(familyLifeControllerProvider.notifier)
      .attachmentUrl(widget.attachment.path);

  ChatAttachment get attachment => widget.attachment;
  Color get foreground => widget.foreground;

  @override
  Widget build(BuildContext context) =>
      FutureBuilder<String?>(future: _url, builder: _body);

  Widget _body(BuildContext context, AsyncSnapshot<String?> snap) {
    final url = snap.data;
    final l = context.l10n;
    if (widget.isImage) {
      if (snap.connectionState != ConnectionState.done) {
        return const SizedBox(
          width: 200,
          height: 140,
          child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
        );
      }
      if (url == null) return _failed(l.familyChatImageFailed);
      return GestureDetector(
        onTap: () => unawaited(_enlarge(context, url)),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.network(
            url,
            width: 220,
            fit: BoxFit.cover,
            semanticLabel: attachment.name,
            errorBuilder: (_, _, _) => _failed(l.familyChatImageFailed),
          ),
        ),
      );
    }
    return InkWell(
      onTap: url == null
          ? null
          : () => unawaited(
              launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
            ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(Icons.insert_drive_file, color: foreground),
            const SizedBox(width: ZadSpacing.sm),
            Flexible(
              child: Text(
                attachment.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: ZadType.bodyMedium.copyWith(color: foreground),
              ),
            ),
            const SizedBox(width: ZadSpacing.sm),
            Text(
              _size(attachment.size),
              style: ZadType.labelSmall.copyWith(
                color: foreground.withValues(alpha: 0.7),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _failed(String text) => Padding(
    padding: const EdgeInsets.all(ZadSpacing.sm),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(Icons.broken_image_outlined, color: foreground, size: 18),
        const SizedBox(width: ZadSpacing.xs),
        Text(text, style: ZadType.bodySmall.copyWith(color: foreground)),
      ],
    ),
  );

  Future<void> _enlarge(BuildContext context, String url) => showDialog<void>(
    context: context,
    builder: (d) => Dialog.fullscreen(
      backgroundColor: Colors.black,
      child: Stack(
        children: <Widget>[
          Positioned.fill(
            child: InteractiveViewer(child: Center(child: Image.network(url))),
          ),
          PositionedDirectional(
            top: ZadSpacing.lg,
            end: ZadSpacing.lg,
            child: SafeArea(
              child: IconButton(
                tooltip: MaterialLocalizations.of(d).closeButtonTooltip,
                color: Colors.white,
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.of(d).pop(),
              ),
            ),
          ),
        ],
      ),
    ),
  );

  static String _size(int bytes) => bytes >= 1024 * 1024
      ? '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB'
      : '${(bytes / 1024).ceil()} KB';
}
