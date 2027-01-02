/// «اللي زاد اتعلّمه»: what Zad is waiting to have confirmed and what it has
/// learned about the signed-in account, newest first. A waiting one
/// is answered here; a failed read says so and is never shown as an empty list.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/brain/data/learned_log_remote.dart';
import 'package:zad/features/brain/domain/learned_log.dart';
import 'package:zad/shared/worlds/world_card.dart';
import 'package:zad/shared/worlds/world_scaffold.dart';
import 'package:zad/shared/worlds/world_tone.dart';
import 'package:zad/shared/worlds/zad_world.dart';

/// Opens the page.
Future<void> showWhatILearned(BuildContext context) => Navigator.of(context)
    .push<void>(
      MaterialPageRoute<void>(builder: (_) => const WhatILearnedScreen()),
    );

Duration? _noRetry(int count, Object error) => null;

final FutureProvider<LearnedLog> _learned =
    FutureProvider.autoDispose<LearnedLog>(
      (ref) => ref.watch(learnedLogRemoteProvider).load(),
      retry: _noRetry,
    );

/// The page.
class WhatILearnedScreen extends ConsumerWidget {
  /// Creates the page.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final value = ref.watch(_learned);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ZadWorldScaffold(
        world: ZadWorld.brain,
        tone: ZadWorldTone.dark,
        eyebrow: l.learnedEyebrow,
        title: l.learnedTitle,
        stateLine: l.learnedState,
        stage: const SizedBox(height: ZadSpacing.md),
        slivers: <Widget>[
          SliverPadding(
            padding: const EdgeInsets.all(ZadSpacing.gutter),
            sliver: SliverList.list(
              children: <Widget>[
                ZadWorldCard(
                  child: value.when(
                    loading: () => const LinearProgressIndicator(),
                    error: (_, _) => Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        _Muted(l.trackLoadFailed),
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: TextButton(
                            onPressed: () => ref.invalidate(_learned),
                            style: TextButton.styleFrom(
                              minimumSize: const Size(0, 44),
                            ),
                            child: Text(l.stockSignalsRetry),
                          ),
                        ),
                      ],
                    ),
                    data: (d) => _body(context, d),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static Widget _body(BuildContext context, LearnedLog d) {
    final l = context.l10n;
    if (d.pending.isEmpty && d.log.isEmpty && d.plans.isEmpty) {
      return _Muted(l.learnedEmpty);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (d.pending.isNotEmpty) ...<Widget>[
          _Heading(l.learnedPendingTitle),
          for (final p in d.pending) _Pending(p, key: ValueKey<String>(p.id)),
          const SizedBox(height: ZadSpacing.md),
        ],
        if (d.log.isNotEmpty) ...<Widget>[
          _Heading(l.learnedLogTitle),
          for (final e in d.log)
            _Row(
              e.summary.isEmpty ? l.learnedUnnamed : e.summary,
              e.at == null
                  ? null
                  : MaterialLocalizations.of(context).formatShortDate(e.at!),
            ),
        ],
        if (d.plans.isNotEmpty) ...<Widget>[
          _Heading(l.learnedPlansTitle),
          for (final p in d.plans)
            _Row(
              _planLine(l, p),
              p.at == null
                  ? null
                  : MaterialLocalizations.of(context).formatShortDate(p.at!),
            ),
        ],
      ],
    );
  }

  static String _planLine(ZadL10n l, LearnedPlan p) {
    final phrase = switch (p.result) {
      'done_all' => l.learnedPlanAll,
      'done_part' => l.learnedPlanPart(p.resultValue),
      'changed' => l.learnedPlanChanged,
      _ => null,
    };
    final label = p.label.isEmpty ? l.learnedUnnamed : p.label;
    return phrase == null ? label : '$label — $phrase';
  }
}

/// One waiting for a yes or no.
class _Pending extends ConsumerStatefulWidget {
  const new(this.item, {super.key});

  final LearnedPending item;

  @override
  ConsumerState<_Pending> createState() => _PendingState();
}

class _PendingState extends ConsumerState<_Pending> {
  bool _busy = false;

  Future<void> _answer({required bool right}) async {
    final messenger = ScaffoldMessenger.of(context);
    final failed = context.l10n.learnedAnswerFailed;
    setState(() => _busy = true);
    try {
      await ref
          .read(learnedLogRemoteProvider)
          .answer(widget.item.id, right: right);
    } on Object {
      messenger.showSnackBar(SnackBar(content: Text(failed)));
    }
    if (!mounted) return;
    setState(() => _busy = false);
    // Either way: a refusal can mean it was already answered elsewhere.
    ref.invalidate(_learned);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final summary = widget.item.summary;
    final style = TextButton.styleFrom(minimumSize: const Size(0, 44));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        _Row(summary.isEmpty ? l.learnedUnnamed : summary, null),
        Wrap(
          children: <Widget>[
            TextButton(
              onPressed: _busy ? null : () => _answer(right: true),
              style: style,
              child: Text(l.learnedConfirm),
            ),
            TextButton(
              onPressed: _busy ? null : () => _answer(right: false),
              style: style,
              child: Text(l.learnedReject),
            ),
          ],
        ),
      ],
    );
  }
}

class _Heading extends StatelessWidget {
  const new(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: ZadSpacing.sm),
    child: Text(
      text,
      style: ZadType.titleSmall.copyWith(color: ZadWorldTone.dark.ink),
    ),
  );
}

class _Row extends StatelessWidget {
  const new(this.text, this.date);

  final String text;
  final String? date;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: ZadSpacing.xs),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          text,
          style: ZadType.bodyMedium.copyWith(color: ZadWorldTone.dark.ink),
        ),
        if (date != null) _Muted(date!),
      ],
    ),
  );
}

class _Muted extends StatelessWidget {
  const new(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: ZadType.bodySmall.copyWith(color: ZadWorldTone.dark.inkMuted),
  );
}
