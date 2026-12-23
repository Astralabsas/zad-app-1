/// The brain page's two added cards, in its own dark world: "اتعلّمت الأسبوع
/// ده" (what Zad learned) and "قرارات تقدر ترجع فيها" (what it changed). Both
/// read `zad_view_brain_week`; the server classifies and says which items it
/// will take back, and `zad_agent_undo` does the taking back. Nothing here
/// decides anything.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/core/period/when_label.dart';
import 'package:zad/features/brain/application/agent_actions_controller.dart';
import 'package:zad/features/brain/data/agent_actions_repository.dart';
import 'package:zad/features/brain/data/brain_week_remote.dart';
import 'package:zad/features/brain/domain/agent_action.dart';
import 'package:zad/features/brain/domain/brain_week.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';
import 'package:zad/shared/worlds/world_card.dart';
import 'package:zad/shared/worlds/world_tone.dart';

/// Which list of the week.
enum BrainWeekKind {
  /// What Zad learned about the customer.
  learned,

  /// What Zad recorded or changed.
  decisions,
}

/// How many rows show before "show all".
const int kBrainWeekPreview = 5;

/// One of the week's lists as a card.
class BrainWeekCard extends ConsumerStatefulWidget {
  /// Creates the card.
  const new({required this.kind, super.key});

  /// Which list.
  final BrainWeekKind kind;

  @override
  ConsumerState<BrainWeekCard> createState() => _BrainWeekCardState();
}

class _BrainWeekCardState extends ConsumerState<BrainWeekCard> {
  bool _all = false;
  String? _undoing;

  Future<void> _undo(BrainWeekItem item) async {
    final l = context.l10n;
    final label = agentToolLabel(item.toolName, l);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l.brainWeekUndoConfirmTitle(label)),
        content: Text(l.brainWeekUndoConfirmBody),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l.brainWeekUndoKeep),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l.brainWeekUndo),
          ),
        ],
      ),
    );
    if (!(confirmed ?? false) || !mounted) return;

    setState(() => _undoing = item.id);
    final outcome = await ref
        .read(agentActionsRepositoryProvider)
        .undo(item.toAction());
    if (!mounted) return;
    setState(() => _undoing = null);
    final message = switch (outcome) {
      Undone() => l.brainWeekUndoDone(label),
      UndoRefused(:final failure) => failure.text(l),
    };
    if (outcome is Undone) {
      ref
          .read(agentActionsControllerProvider.notifier)
          .afterUndoElsewhere(outcome.table ?? item.targetTable);
    }
    ref.invalidate(brainWeekProvider);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    const tone = ZadWorldTone.dark;
    final isLearned = widget.kind == BrainWeekKind.learned;
    final title = isLearned ? l.brainWeekTitle : l.brainDecisionsTitle;
    final subtitle = isLearned ? l.brainWeekSubtitle : l.brainDecisionsSubtitle;
    final week = ref.watch(brainWeekProvider);

    return ZadWorldCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              DecoratedBox(
                decoration: BoxDecoration(
                  color: ZadWorldColors.darkGlow.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(ZadSpacing.md),
                  child: Icon(
                    isLearned ? ZadIcons.memory : ZadIcons.undo,
                    color: ZadWorldColors.darkGlow,
                    size: 22,
                  ),
                ),
              ),
              const SizedBox(width: ZadSpacing.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      style: ZadType.titleSmall.copyWith(color: tone.ink),
                    ),
                    const SizedBox(height: ZadSpacing.xs),
                    Text(
                      subtitle,
                      style: ZadType.bodySmall.copyWith(color: tone.inkMuted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: ZadSpacing.md),
          ...week.when(
            loading: () => <Widget>[
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(ZadSpacing.lg),
                  child: SizedBox.square(
                    dimension: 22,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              ),
            ],
            error: (_, _) => <Widget>[
              _Notice(
                title: l.brainWeekFailedTitle,
                body: l.brainWeekFailedBody,
                action: TextButton(
                  style: TextButton.styleFrom(minimumSize: const Size(0, 44)),
                  onPressed: () => ref.invalidate(brainWeekProvider),
                  child: Text(l.brainWeekRetry),
                ),
              ),
            ],
            data: (data) =>
                _rows(context, isLearned ? data.learned : data.decisions),
          ),
        ],
      ),
    );
  }

  List<Widget> _rows(BuildContext context, List<BrainWeekItem> items) {
    final l = context.l10n;
    const tone = ZadWorldTone.dark;
    if (items.isEmpty) {
      final learned = widget.kind == BrainWeekKind.learned;
      return <Widget>[
        _Notice(
          title: learned ? l.brainWeekEmptyTitle : l.brainDecisionsEmptyTitle,
          body: learned ? l.brainWeekEmptyBody : l.brainDecisionsEmptyBody,
        ),
      ];
    }
    final now = ref.read(nowProvider)();
    final zone = ref.read(accountTimeZoneProvider);
    final shown = _all ? items : items.take(kBrainWeekPreview).toList();
    return <Widget>[
      for (final item in shown)
        _Row(
          item: item,
          when: whenLabel(context.l10n, item.createdAt, now, zone),
          undoing: _undoing == item.id,
          busy: _undoing != null,
          onUndo: () => _undo(item),
        ),
      if (items.length > kBrainWeekPreview)
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton(
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 44),
              foregroundColor: ZadWorldColors.darkGlow,
            ),
            onPressed: () => setState(() => _all = !_all),
            child: Text(
              _all ? l.brainWeekShowLess : l.brainWeekShowAll(items.length),
              style: ZadType.labelMedium.copyWith(color: tone.ink),
            ),
          ),
        ),
    ];
  }
}

class _Notice extends StatelessWidget {
  const new({required this.title, required this.body, this.action});

  final String title;
  final String body;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    const tone = ZadWorldTone.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(title, style: ZadType.titleSmall.copyWith(color: tone.ink)),
        const SizedBox(height: ZadSpacing.xs),
        Text(body, style: ZadType.bodySmall.copyWith(color: tone.inkMuted)),
        ?action,
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const new({
    required this.item,
    required this.when,
    required this.undoing,
    required this.busy,
    required this.onUndo,
  });

  final BrainWeekItem item;
  final String when;
  final bool undoing;
  final bool busy;
  final VoidCallback onUndo;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    const tone = ZadWorldTone.dark;
    final summary = item.summary?.trim() ?? '';
    final Widget trailing;
    if (item.isUndone) {
      trailing = _Tag(l.brainWeekUndone);
    } else if (item.undoable) {
      trailing = OutlinedButton.icon(
        onPressed: busy ? null : onUndo,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 44),
          foregroundColor: ZadWorldColors.darkGlow,
        ),
        icon: undoing
            ? const SizedBox.square(
                dimension: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(ZadIcons.undo, size: 16),
        label: Text(l.brainWeekUndo),
      );
    } else {
      trailing = _Tag(l.brainWeekNotUndoable);
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: ZadSpacing.sm),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  agentToolLabel(item.toolName, l),
                  style: ZadType.titleSmall.copyWith(color: tone.ink),
                ),
                if (summary.isNotEmpty) ...<Widget>[
                  const SizedBox(height: ZadSpacing.xs),
                  Text(
                    summary,
                    style: ZadType.bodySmall.copyWith(color: tone.inkMuted),
                  ),
                ],
                const SizedBox(height: ZadSpacing.xs),
                Text(
                  '${agentSourceLabel(item.source, l)} · $when',
                  style: ZadType.labelSmall.copyWith(color: tone.inkMuted),
                ),
              ],
            ),
          ),
          const SizedBox(width: ZadSpacing.sm),
          trailing,
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const new(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: ZadType.labelSmall.copyWith(color: ZadWorldTone.dark.inkMuted),
  );
}
