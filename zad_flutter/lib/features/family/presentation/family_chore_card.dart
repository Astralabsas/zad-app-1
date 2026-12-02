/// E27c: the chat card of a chore handed to a member (`CHORE_ASSIGN`,
/// metadata `{chore_id}`). It shows the chore's own state, so it never goes
/// stale: the assignee answers (accept, or decline with a reason), the one
/// who handed it over sees where it stands and may take it back. Every
/// decision is the server's; this only asks and shows.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/family/application/family_life_controller.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/family/domain/family_life.dart';
import 'package:zad/shared/family/presentation/medicine_task_panel.dart';
import 'package:zad/shared/worlds/world_card.dart';

/// The card.
class ChoreAssignCard extends ConsumerWidget {
  /// Creates it.
  const new({
    required this.message,
    required this.me,
    required this.members,
    super.key,
  });

  /// The `CHORE_ASSIGN` message.
  final FamilyMessage message;

  /// The viewer's member row.
  final FamilyMember me;

  /// The family.
  final List<FamilyMember> members;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final choreId = message.meta['chore_id'];
    final chore = ref.watch(
      familyLifeControllerProvider.select(
        (v) => v.chores.where((c) => c.id == choreId).firstOrNull,
      ),
    );
    return FractionallySizedBox(
      widthFactor: 0.9,
      alignment: AlignmentDirectional.centerStart,
      child: ZadWorldCard(
        child: chore == null
            ? Row(
                children: <Widget>[
                  Icon(ZadIcons.chore, color: ZadColors.inkMuted),
                  const SizedBox(width: ZadSpacing.sm),
                  Expanded(
                    child: Text(
                      l.choreCardGone,
                      style: ZadType.bodyMedium.copyWith(
                        color: ZadColors.inkMuted,
                      ),
                    ),
                  ),
                ],
              )
            : chore.medicine != null
            ? MedicineTaskPanel(chore: chore, meId: me.id, members: members)
            : _Body(chore: chore, me: me, members: members),
      ),
    );
  }
}

class _Body extends ConsumerStatefulWidget {
  const new({required this.chore, required this.me, required this.members});

  final Chore chore;
  final FamilyMember me;
  final List<FamilyMember> members;

  @override
  ConsumerState<_Body> createState() => _BodyState();
}

class _BodyState extends ConsumerState<_Body> {
  bool _busy = false;

  Future<void> _run(Future<bool> Function() action) async {
    setState(() => _busy = true);
    await action();
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _reject() async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => const _RejectDialog(),
    );
    if (reason == null || !mounted) return;
    final controller = ref.read(familyLifeControllerProvider.notifier);
    await _run(
      () => controller.respondToChore(
        widget.chore,
        accept: false,
        reason: reason.isEmpty ? null : reason,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final chore = widget.chore;
    final me = widget.me;
    final controller = ref.read(familyLifeControllerProvider.notifier);
    final assignee = widget.members
        .where((m) => m.id == chore.assignedTo)
        .firstOrNull;
    final isAssignee = chore.assignedTo == me.id;
    final isAssigner = chore.assignedBy == me.id;
    final answering = chore.response == ChoreResponse.pending && isAssignee;
    final (String status, Color tone) = chore.isCompleted
        ? (l.choreStatusDone, ZadWorldColors.family)
        : switch (chore.response) {
            ChoreResponse.pending => (
              l.choreStatusPending,
              ZadColors.mustardOchre,
            ),
            ChoreResponse.accepted => (
              l.choreStatusAccepted,
              ZadWorldColors.family,
            ),
            ChoreResponse.rejected => (
              l.choreStatusRejected,
              ZadColors.terracottaRust,
            ),
          };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            const Icon(ZadIcons.chore, color: ZadWorldColors.family),
            const SizedBox(width: ZadSpacing.sm),
            Expanded(child: Text(chore.title, style: ZadType.titleSmall)),
            Text(status, style: ZadType.labelMedium.copyWith(color: tone)),
          ],
        ),
        const SizedBox(height: ZadSpacing.xs),
        Text(
          <String>[
            if (assignee != null) l.choreCardAssignee(assignee.alias),
            if (chore.minutes != null) l.choreCardMinutes('${chore.minutes}'),
          ].join(' · '),
          style: ZadType.bodySmall.copyWith(color: ZadColors.inkMuted),
        ),
        if (chore.response == ChoreResponse.rejected &&
            (chore.responseReason ?? '').isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: ZadSpacing.xs),
            child: Text(
              l.choreCardReason(chore.responseReason!),
              style: ZadType.bodySmall,
            ),
          ),
        if (answering) ...<Widget>[
          const SizedBox(height: ZadSpacing.md),
          Row(
            children: <Widget>[
              FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
                onPressed: _busy
                    ? null
                    : () => unawaited(
                        _run(
                          () => controller.respondToChore(chore, accept: true),
                        ),
                      ),
                child: Text(l.choreAccept),
              ),
              const SizedBox(width: ZadSpacing.sm),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  foregroundColor: ZadColors.terracottaRust,
                ),
                onPressed: _busy ? null : () => unawaited(_reject()),
                child: Text(l.choreReject),
              ),
            ],
          ),
        ] else if (isAssigner &&
            !chore.isCompleted &&
            chore.response == ChoreResponse.pending) ...<Widget>[
          const SizedBox(height: ZadSpacing.sm),
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(0, 44)),
            onPressed: _busy
                ? null
                : () =>
                      unawaited(_run(() => controller.undoChoreAssign(chore))),
            child: Text(l.choreUndoAssign),
          ),
        ],
      ],
    );
  }
}

class _RejectDialog extends StatefulWidget {
  const new();

  @override
  State<_RejectDialog> createState() => _RejectDialogState();
}

class _RejectDialogState extends State<_RejectDialog> {
  final TextEditingController _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return AlertDialog(
      title: Text(l.choreReject),
      content: TextField(
        controller: _reason,
        autofocus: true,
        maxLength: 300,
        decoration: InputDecoration(labelText: l.choreRejectReasonLabel),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l.commonCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_reason.text.trim()),
          child: Text(l.choreRejectConfirm),
        ),
      ],
    );
  }
}
