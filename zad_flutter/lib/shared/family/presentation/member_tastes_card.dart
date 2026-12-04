/// E33 7.9: one member's liked and disliked foods. Meal suggestions use them;
/// nothing is forbidden and no advice is given.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/components/zad_field_dialog.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/family/data/member_tastes_remote.dart';

/// The card; [wrap] puts it in the page's own card. Shows nothing at all when
/// this viewer may not see the member's tastes.
class MemberTastesCard extends ConsumerWidget {
  /// [memberId] is a `family_members.id`, or null for the account itself.
  const new({required this.memberId, required this.wrap, super.key});

  /// Whose.
  final String? memberId;

  /// The page's card around the content.
  final Widget Function(Widget child) wrap;

  Future<void> _write(
    BuildContext context,
    WidgetRef ref,
    Future<void> Function(MemberTastesRemote remote) action,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final failed = context.l10n.staplesNotSaved;
    try {
      await action(ref.read(memberTastesRemoteProvider));
    } on Object catch (error) {
      debugPrint('taste not saved: $error');
      messenger.showSnackBar(SnackBar(content: Text(failed)));
    }
    if (context.mounted) ref.invalidate(memberTastesProvider(memberId));
  }

  Future<void> _add(
    BuildContext context,
    WidgetRef ref, {
    required bool liked,
  }) async {
    final l = context.l10n;
    final item = await showFieldDialog<String>(
      context: context,
      initial: <String>[''],
      builder: (dialog, fields) => AlertDialog(
        title: Text(liked ? l.tasteAddLike : l.tasteAddDislike),
        content: TextField(
          controller: fields.first,
          autofocus: true,
          maxLength: 60,
          decoration: InputDecoration(hintText: l.tasteHint),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(),
            child: Text(l.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(fields.first.text.trim()),
            child: Text(l.traitCardSave),
          ),
        ],
      ),
    );
    if (item == null || item.length < 2 || !context.mounted) return;
    await _write(context, ref, (r) => r.set(memberId, item, liked: liked));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final quiet = ZadType.bodySmall.copyWith(color: ZadColors.inkMuted);
    final state = ref.watch(memberTastesProvider(memberId));
    final content = switch (state) {
      AsyncValue(hasError: true) => <Widget>[Text(l.tasteFailed, style: quiet)],
      AsyncValue(value: final MemberTastes m) => <Widget>[
        Text(l.tasteBody, style: quiet),
        const SizedBox(height: ZadSpacing.sm),
        if (m.tastes.isEmpty) Text(l.tasteEmpty, style: quiet),
        for (final t in m.tastes)
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  t.liked ? l.tasteLikes(t.item) : l.tasteDislikes(t.item),
                  style: ZadType.bodyMedium,
                ),
              ),
              if (t.canDelete)
                IconButton(
                  tooltip: l.traitCardDelete,
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  icon: const Icon(ZadIcons.delete, size: 18),
                  onPressed: () => unawaited(
                    _write(context, ref, (r) => r.remove(t.id)),
                  ),
                ),
            ],
          ),
        if (m.canAdd)
          Wrap(
            children: <Widget>[
              for (final liked in const <bool>[true, false])
                TextButton(
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  onPressed: () =>
                      unawaited(_add(context, ref, liked: liked)),
                  child: Text(liked ? l.tasteAddLike : l.tasteAddDislike),
                ),
            ],
          ),
      ],
      // Not this viewer's to see.
      AsyncData() => null,
      _ => const <Widget>[LinearProgressIndicator()],
    };
    if (content == null) return const SizedBox.shrink();
    return wrap(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(l.tasteTitle, style: ZadType.titleSmall),
          ...content,
        ],
      ),
    );
  }
}
