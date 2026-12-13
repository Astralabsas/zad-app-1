/// Who asked to join with the family's public code, for an admin to answer.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/domain/family.dart';

/// One row per waiting person: accept as an adult, accept as a child (the
/// server makes the role `child`), or decline. Nothing when nobody waits.
class FamilyJoinRequestsCard extends ConsumerWidget {
  /// Creates the card.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(familyControllerProvider);
    if (!view.isAdmin || view.requests.isEmpty) return const SizedBox.shrink();
    final l = context.l10n;
    final controller = ref.read(familyControllerProvider.notifier);
    void decide(JoinRequest r, {required bool approve, String? kind}) =>
        unawaited(controller.decideJoin(r, approve: approve, kind: kind));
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
              Text(l.familyJoinReqTitle, style: ZadType.titleMedium),
              for (final r in view.requests) ...<Widget>[
                const SizedBox(height: ZadSpacing.sm),
                Text(r.alias.isEmpty ? '—' : r.alias, style: ZadType.bodyLarge),
                Wrap(
                  spacing: ZadSpacing.xs,
                  children: <Widget>[
                    FilledButton(
                      onPressed: view.isBusy
                          ? null
                          : () => decide(r, approve: true),
                      child: Text(l.familyJoinReqApproveAdult),
                    ),
                    OutlinedButton(
                      onPressed: view.isBusy
                          ? null
                          : () => decide(r, approve: true, kind: 'child'),
                      child: Text(l.familyJoinReqApproveChild),
                    ),
                    TextButton(
                      onPressed: view.isBusy
                          ? null
                          : () => decide(r, approve: false),
                      style: TextButton.styleFrom(
                        foregroundColor: ZadColors.terracottaRust,
                      ),
                      child: Text(l.familyJoinReqReject),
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
