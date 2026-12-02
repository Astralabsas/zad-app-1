/// E28 item 8: the way in when notification access is gone. The customer
/// pastes the bank or bill message here (or shares it to Zad), and it goes up
/// the same road a heard notification does, marked `shared_text`. Nothing is
/// recorded on this side: the server's gate decides and asks.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/foundation/squircle.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/bank/data/notification_ingest.dart';

/// The longest message sent: a bank text is a few lines.
const int kMaxSharedMessage = 2000;

/// Queues [text] for the server's notification gate. Returns whether it was
/// queued; false for empty text, no signed-in user, or a storage failure.
Future<bool> forwardSharedMessage(WidgetRef ref, String text) async {
  final trimmed = text.trim();
  final userId = ref.read(signedInUserIdProvider)();
  if (trimmed.isEmpty || userId == null || userId.isEmpty) return false;
  try {
    await ingestSharedText(
      outbox: ref.read(outboxProvider),
      newId: const Uuid().v4,
      userId: userId,
      text: trimmed.length > kMaxSharedMessage
          ? trimmed.substring(0, kMaxSharedMessage)
          : trimmed,
    );
    return true;
  } on Object {
    return false;
  }
}

/// Opens the sheet.
Future<void> showPasteMessageSheet(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: ZadColors.surface,
      shape: zadSquircle(ZadRadii.sheet),
      builder: (_) => const PasteMessageSheet(),
    );

/// The paste sheet.
class PasteMessageSheet extends ConsumerStatefulWidget {
  /// Creates the sheet.
  const new({super.key});

  @override
  ConsumerState<PasteMessageSheet> createState() => _PasteMessageSheetState();
}

class _PasteMessageSheetState extends ConsumerState<PasteMessageSheet> {
  final TextEditingController _text = TextEditingController();
  bool _sending = false;
  bool _failed = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final sent = context.l10n.pasteMessageSent;
    setState(() {
      _sending = true;
      _failed = false;
    });
    final ok = await forwardSharedMessage(ref, _text.text);
    if (!mounted) return;
    if (ok) {
      navigator.pop();
      messenger.showSnackBar(SnackBar(content: Text(sent)));
    } else {
      setState(() {
        _sending = false;
        _failed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        ZadSpacing.lg,
        0,
        ZadSpacing.lg,
        ZadSpacing.lg + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(l10n.pasteMessageTitle, style: ZadType.titleMedium),
            const SizedBox(height: ZadSpacing.sm),
            Text(
              l10n.pasteMessageBody,
              style: ZadType.bodySmall.copyWith(color: ZadColors.inkMuted),
            ),
            const SizedBox(height: ZadSpacing.md),
            TextField(
              controller: _text,
              minLines: 3,
              maxLines: 6,
              maxLength: kMaxSharedMessage,
              onChanged: (_) => setState(() => _failed = false),
              decoration: InputDecoration(
                hintText: l10n.pasteMessageHint,
                errorText: _failed ? l10n.pasteMessageFailed : null,
              ),
            ),
            const SizedBox(height: ZadSpacing.md),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(44, 48)),
              onPressed: _text.text.trim().isEmpty || _sending ? null : _send,
              child: Text(l10n.pasteMessageSend),
            ),
          ],
        ),
      ),
    );
  }
}
