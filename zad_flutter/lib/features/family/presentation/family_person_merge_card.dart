/// Two people the household may have entered twice, for the admin to decide.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/data/person_merge_remote.dart';

/// One row per open suggestion: merge, or keep apart. Nothing for anyone but
/// the admin, or when nothing is open.
class FamilyPersonMergeCard extends ConsumerStatefulWidget {
  /// Creates the card.
  const new({super.key});

  @override
  ConsumerState<FamilyPersonMergeCard> createState() =>
      _FamilyPersonMergeCardState();
}

class _FamilyPersonMergeCardState extends ConsumerState<FamilyPersonMergeCard> {
  bool _busy = false;

  Future<void> _decide(PersonMergeSuggestion s, {required bool accept}) async {
    setState(() => _busy = true);
    try {
      await ref
          .read(personMergeRemoteProvider)
          .resolve(s.id, accept: accept);
    } on Object {
      // The list below is re-read either way, so a refused answer shows as
      // the suggestion still being there.
    }
    ref.invalidate(personMergeOpenProvider);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(familyControllerProvider.select((v) => v.isAdmin))) {
      return const SizedBox.shrink();
    }
    final items = ref.watch(personMergeOpenProvider).value ??
        const <PersonMergeSuggestion>[];
    if (items.isEmpty) return const SizedBox.shrink();
    final l = context.l10n;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: ZadSpacing.gutter,
        vertical: ZadSpacing.sm,
      ),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(ZadSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              for (final s in items) ...<Widget>[
                Text(
                  l.familyPersonMergeTitle(s.nameA, s.nameB),
                  style: ZadType.bodyLarge,
                ),
                Wrap(
                  spacing: ZadSpacing.xs,
                  children: <Widget>[
                    FilledButton(
                      onPressed: _busy
                          ? null
                          : () => unawaited(_decide(s, accept: true)),
                      child: Text(l.familyPersonMergeYes),
                    ),
                    OutlinedButton(
                      onPressed: _busy
                          ? null
                          : () => unawaited(_decide(s, accept: false)),
                      child: Text(l.familyPersonMergeNo),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
