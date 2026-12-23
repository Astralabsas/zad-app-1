/// «ماركات بيتك»: what the home said about an item, each with «امسح».
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/components/zad_card.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/brain/data/item_preferences_remote.dart';

Duration? _noRetry(int count, Object error) => null;

final FutureProvider<List<ItemPreference>> _preferences =
    FutureProvider.autoDispose<List<ItemPreference>>(
      (ref) => ref.watch(itemPreferencesRemoteProvider).load(),
      retry: _noRetry,
    );

/// The card.
class ItemPreferencesCard extends ConsumerWidget {
  /// Creates the card.
  const new({super.key});

  Future<void> _clear(BuildContext context, WidgetRef ref, String id) async {
    final l = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    var text = l.itemPrefCleared;
    try {
      await ref.read(itemPreferencesRemoteProvider).clear(id);
    } on Object {
      text = l.itemPrefClearFailed;
    }
    messenger.showSnackBar(SnackBar(content: Text(text)));
    if (context.mounted) ref.invalidate(_preferences);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final muted = ZadType.bodySmall.copyWith(color: ZadColors.inkMuted);
    final value = ref.watch(_preferences);
    return ZadCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(l.itemPrefTitle, style: ZadType.titleSmall),
          const SizedBox(height: ZadSpacing.xs),
          if (value.hasError) ...<Widget>[
            Text(l.trackLoadFailed, style: muted),
            TextButton(
              onPressed: () => ref.invalidate(_preferences),
              child: Text(l.stockSignalsRetry),
            ),
          ] else if (value.value case final items?) ...<Widget>[
            if (items.isEmpty) Text(l.itemPrefEmpty, style: muted),
            for (final p in items)
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      l.itemPrefLine(p.kind, p.item, p.brand),
                      style: ZadType.bodyMedium,
                    ),
                  ),
                  TextButton(
                    key: ValueKey<String>('item-pref-clear-${p.id}'),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    onPressed: () => unawaited(_clear(context, ref, p.id)),
                    child: Text(l.itemPrefClear),
                  ),
                ],
              ),
          ] else
            const LinearProgressIndicator(),
        ],
      ),
    );
  }
}
