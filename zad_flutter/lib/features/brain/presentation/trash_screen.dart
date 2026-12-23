/// «المحذوفات»: what was deleted in the last 30 days, each with its way back.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/brain/data/trash_remote.dart';

/// Opens the page.
Future<void> showTrash(BuildContext context) => Navigator.of(context)
    .push<void>(MaterialPageRoute<void>(builder: (_) => const TrashScreen()));

Duration? _noRetry(int count, Object error) => null;

final FutureProvider<List<TrashItem>> _trash =
    FutureProvider.autoDispose<List<TrashItem>>(
      (ref) => ref.watch(trashRemoteProvider).load(),
      retry: _noRetry,
    );

/// The page.
class TrashScreen extends ConsumerStatefulWidget {
  /// Creates the page.
  const new({super.key});

  @override
  ConsumerState<TrashScreen> createState() => _TrashScreenState();
}

class _TrashScreenState extends ConsumerState<TrashScreen> {
  int? _busy;

  Future<void> _restore(int id) async {
    final l = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = id);
    var text = l.trashRestored;
    try {
      await ref.read(trashRemoteProvider).restore(id);
    } on Object {
      text = l.trashRestoreFailed;
    }
    messenger.showSnackBar(SnackBar(content: Text(text)));
    if (!mounted) return;
    setState(() => _busy = null);
    ref.invalidate(_trash);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final muted = ZadType.bodyMedium.copyWith(color: ZadColors.inkMuted);
    return Scaffold(
      appBar: AppBar(title: Text(l.trashTitle)),
      body: ref
          .watch(_trash)
          .when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) => Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(l.trackLoadFailed, style: muted),
                  TextButton(
                    onPressed: () => ref.invalidate(_trash),
                    child: Text(l.stockSignalsRetry),
                  ),
                ],
              ),
            ),
            data: (items) => ListView(
              padding: const EdgeInsets.all(ZadSpacing.gutter),
              children: <Widget>[
                Text(items.isEmpty ? l.trashEmpty : l.trashNote, style: muted),
                for (final i in items)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(i.name.isEmpty ? l.trashKind(i.table) : i.name),
                    subtitle: Text(
                      <String>[
                        if (i.name.isNotEmpty) l.trashKind(i.table),
                        if (i.at case final at?)
                          MaterialLocalizations.of(context).formatShortDate(at),
                      ].join(' · '),
                    ),
                    trailing: TextButton(
                      onPressed: _busy == null
                          ? () => unawaited(_restore(i.id))
                          : null,
                      child: Text(l.trashRestore),
                    ),
                  ),
              ],
            ),
          ),
    );
  }
}
