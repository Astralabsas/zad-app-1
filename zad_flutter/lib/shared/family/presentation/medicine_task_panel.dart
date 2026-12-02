/// One medicine refill task as the family world shows it, in the chat card
/// and on the pharmacy screen: the medicine and whom it is for, how many days
/// are left, the pharmacy step (the nearest pharmacies the server found), and
/// the one responsible person's three answers: take it, turn it down, record
/// the refill. Nothing here decides anything: the server picked the person,
/// worded the proposal and keeps the stock; every button is one server call
/// and the refill has an undo.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/components/zad_field_dialog.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/family/application/medicine_tasks_controller.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/family/domain/family_life.dart';

/// The task's body. [chore] must carry a [Chore.medicine].
class MedicineTaskPanel extends ConsumerStatefulWidget {
  /// Creates the panel.
  const new({
    required this.chore,
    required this.meId,
    required this.members,
    super.key,
  });

  /// The refill task (`chore.medicine != null`).
  final Chore chore;

  /// The viewer's member row id.
  final String meId;

  /// The family.
  final List<FamilyMember> members;

  @override
  ConsumerState<MedicineTaskPanel> createState() => _MedicineTaskPanelState();
}

class _MedicineTaskPanelState extends ConsumerState<MedicineTaskPanel> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _say(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _reject() async {
    final reason = await showFieldDialog<String>(
      context: context,
      initial: const <String>[''],
      builder: (context, fields) {
        final l = context.l10n;
        return AlertDialog(
          title: Text(l.choreReject),
          content: TextField(
            controller: fields[0],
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
              onPressed: () => Navigator.of(context).pop(fields[0].text.trim()),
              child: Text(l.choreRejectConfirm),
            ),
          ],
        );
      },
    );
    if (reason == null || !mounted) return;
    await _run(() async {
      await ref
          .read(medicineTasksControllerProvider.notifier)
          .respond(
            widget.chore,
            accept: false,
            reason: reason.isEmpty ? null : reason,
          );
    });
  }

  Future<void> _record() async {
    final task = widget.chore.medicine!;
    final quantity = await showFieldDialog<int>(
      context: context,
      initial: <String>['${task.suggestedQty}'],
      builder: (context, fields) {
        final l = context.l10n;
        return _QuantityDialog(field: fields[0], l: l);
      },
    );
    if (quantity == null || !mounted) return;
    final l = context.l10n;
    await _run(() async {
      final sent = await ref
          .read(medicineTasksControllerProvider.notifier)
          .done(widget.chore, quantity: quantity);
      _say(sent ? l.medTaskRecorded : l.medTaskQueued);
    });
  }

  Future<void> _undo() async {
    final l = context.l10n;
    await _run(() async {
      final ok = await ref
          .read(medicineTasksControllerProvider.notifier)
          .undoDone(widget.chore);
      _say(ok ? l.medTaskUndone : l.medTaskUndoFailed);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final chore = widget.chore;
    final task = chore.medicine!;
    final queued = ref.watch(
      medicineTasksControllerProvider.select(
        (v) => v.queued.contains(chore.id),
      ),
    );
    final assignee = widget.members
        .where((m) => m.id == chore.assignedTo)
        .firstOrNull;
    final isAssignee = chore.assignedTo == widget.meId;
    final answering = chore.response == ChoreResponse.pending && isAssignee;
    final canRecord =
        isAssignee &&
        !chore.isCompleted &&
        chore.response != ChoreResponse.pending &&
        !queued;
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
            const Icon(ZadIcons.pharmacy, color: ZadWorldColors.pharmacy),
            const SizedBox(width: ZadSpacing.sm),
            Expanded(child: Text(chore.title, style: ZadType.titleSmall)),
            Text(status, style: ZadType.labelMedium.copyWith(color: tone)),
          ],
        ),
        const SizedBox(height: ZadSpacing.xs),
        Text(
          <String>[
            if (task.person.isNotEmpty) l.medTaskForPerson(task.person),
            if (task.daysLeft <= 0)
              l.medTaskNotEnoughToday
            else
              l.medTaskDaysLeft(task.daysLeft),
            if (assignee != null) l.choreCardAssignee(assignee.alias),
          ].join(' · '),
          style: ZadType.bodySmall.copyWith(color: ZadColors.inkMuted),
        ),
        if (!chore.isCompleted) ...<Widget>[
          const SizedBox(height: ZadSpacing.sm),
          Text(l.medTaskPharmacyStep, style: ZadType.labelMedium),
          const SizedBox(height: ZadSpacing.xs),
          if (task.pharmacies.isEmpty)
            Text(
              l.medTaskNoPharmacy,
              style: ZadType.bodySmall.copyWith(color: ZadColors.inkMuted),
            )
          else
            for (final p in task.pharmacies)
              Padding(
                padding: const EdgeInsets.only(bottom: ZadSpacing.xs),
                child: Row(
                  children: <Widget>[
                    const Icon(
                      ZadIcons.location,
                      size: 16,
                      color: ZadWorldColors.pharmacy,
                    ),
                    const SizedBox(width: ZadSpacing.xs),
                    Expanded(
                      child: Text(
                        l.medTaskNearest(p.name, p.meters),
                        style: ZadType.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
        ],
        if (chore.response == ChoreResponse.rejected &&
            (chore.responseReason ?? '').isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: ZadSpacing.xs),
            child: Text(
              l.choreCardReason(chore.responseReason!),
              style: ZadType.bodySmall,
            ),
          ),
        if (queued)
          Padding(
            padding: const EdgeInsets.only(top: ZadSpacing.sm),
            child: Text(
              l.medTaskQueued,
              style: ZadType.bodySmall.copyWith(color: ZadColors.mustardOchre),
            ),
          ),
        if (answering) ...<Widget>[
          const SizedBox(height: ZadSpacing.md),
          Wrap(
            spacing: ZadSpacing.sm,
            runSpacing: ZadSpacing.sm,
            children: <Widget>[
              FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
                onPressed: _busy
                    ? null
                    : () => unawaited(
                        _run(() async {
                          await ref
                              .read(medicineTasksControllerProvider.notifier)
                              .respond(chore, accept: true);
                        }),
                      ),
                child: Text(l.choreAccept),
              ),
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
        ] else if (canRecord) ...<Widget>[
          const SizedBox(height: ZadSpacing.md),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
            onPressed: _busy ? null : () => unawaited(_record()),
            child: Text(l.medTaskDoneButton),
          ),
        ] else if (chore.isCompleted && isAssignee) ...<Widget>[
          const SizedBox(height: ZadSpacing.sm),
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(0, 44)),
            onPressed: _busy ? null : () => unawaited(_undo()),
            child: Text(l.medTaskUndo),
          ),
        ],
      ],
    );
  }
}

class _QuantityDialog extends StatefulWidget {
  const new({required this.field, required this.l});

  final TextEditingController field;
  final ZadL10n l;

  @override
  State<_QuantityDialog> createState() => _QuantityDialogState();
}

class _QuantityDialogState extends State<_QuantityDialog> {
  String? _error;

  void _confirm() {
    final n = int.tryParse(widget.field.text.trim());
    if (n == null || n < 1 || n > 10000) {
      setState(() => _error = widget.l.medTaskQtyInvalid);
      return;
    }
    Navigator.of(context).pop(n);
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.l;
    return AlertDialog(
      title: Text(l.medTaskQtyTitle),
      content: TextField(
        controller: widget.field,
        autofocus: true,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(
          labelText: l.medTaskQtyLabel,
          errorText: _error,
        ),
        onSubmitted: (_) => _confirm(),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l.commonCancel),
        ),
        FilledButton(onPressed: _confirm, child: Text(l.medTaskQtyConfirm)),
      ],
    );
  }
}
