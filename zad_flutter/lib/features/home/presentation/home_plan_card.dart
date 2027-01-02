/// «خطة البيت»: what needs looking at, what is left, what is arranged and what
/// is done. Read only; accept and decline stay in the requests under it.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/home/data/home_plan_remote.dart';
import 'package:zad/features/home/presentation/plan_line.dart';
import 'package:zad/shared/chat/application/chat_controller.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/navigation/shell_navigation.dart';
import 'package:zad/shared/worlds/world_card.dart';

/// The home's plan. With no plan yet, a family of two or more is shown what it
/// is for and how to start; anyone else sees nothing.
class HomePlanCard extends ConsumerStatefulWidget {
  /// Creates the card.
  const new({super.key});

  @override
  ConsumerState<HomePlanCard> createState() => _HomePlanCardState();
}

class _HomePlanCardState extends ConsumerState<HomePlanCard> {
  bool _doneOpen = false;

  // The server writes these in Arabic, whatever the app's language.
  Widget _line(String text, [PlanLineState? state]) => PlanLine(text, state);

  void _toChat(String text) {
    ref.read(chatPrefillProvider.notifier).offer(text);
    ref.read(shellNavigationProvider.notifier).open(ShellTab.chat);
  }

  Widget _start() {
    final l = context.l10n;
    return Padding(
      padding: const EdgeInsets.only(bottom: ZadSpacing.sm),
      child: ZadWorldCard(
        key: const ValueKey<String>('home-plan-start'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(l.homePlanTitle, style: ZadType.titleMedium),
            const SizedBox(height: ZadSpacing.xs),
            Text(l.homePlanStartBody, style: ZadType.bodyMedium),
            const SizedBox(height: ZadSpacing.sm),
            FilledButton.tonal(
              onPressed: () => _toChat(l.discExampleShare),
              child: Text(l.homePlanStart),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final read = ref.watch(homePlanProvider);
    final plan = read.value;
    if (plan == null) {
      if (!read.hasValue) return const SizedBox.shrink();
      final family = ref.watch(
        familyControllerProvider.select((v) => v.family),
      );
      return (family?.members.length ?? 0) < 2
          ? const SizedBox.shrink()
          : _start();
    }
    final l = context.l10n;
    List<Widget> section(
      String title,
      String key,
      List<String> lines,
    ) => <Widget>[
      if (lines.isNotEmpty) ...<Widget>[
        const SizedBox(height: ZadSpacing.sm),
        Text(title, style: ZadType.labelLarge),
        ...lines.indexed.map((e) => _line(e.$2, plan.states['$key:${e.$1}'])),
      ],
    ];

    return Padding(
      padding: const EdgeInsets.only(bottom: ZadSpacing.sm),
      child: ZadWorldCard(
        key: const ValueKey<String>('home-plan'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(l.homePlanTitle, style: ZadType.titleMedium),
            ...section(l.homePlanAttention, 'now', plan.attention),
            ...section(l.homePlanLeft, 'left', plan.left),
            ...section(l.homePlanSet, 'set', plan.set),
            if (plan.done.isNotEmpty) ...<Widget>[
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  key: const ValueKey<String>('home-plan-done'),
                  onPressed: () => setState(() => _doneOpen = !_doneOpen),
                  icon: Icon(_doneOpen ? Icons.expand_less : Icons.expand_more),
                  label: Text(l.homePlanDone(plan.doneCount)),
                ),
              ),
              if (_doneOpen)
                ...plan.done.indexed.map(
                  (e) => _line(e.$2, plan.states['done:${e.$1}']),
                ),
            ],
            if (plan.more > 0) Text(l.homePlanMore(plan.more)),
            if (plan.money case final money?) ...<Widget>[
              const SizedBox(height: ZadSpacing.sm),
              _line(money),
            ],
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                key: const ValueKey<String>('home-plan-ask'),
                onPressed: () => _toChat(l.homePlanAskText),
                child: Text(l.homePlanAsk),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
