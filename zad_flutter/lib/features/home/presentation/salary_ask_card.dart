/// «نزلّك 9,000. ده المرتب؟» under the money card: one tap starts the month on
/// the day the salary came.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:zad/core/design/components/zad_card.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/home/data/salary_ask_remote.dart';
import 'package:zad/shared/budget/application/budget_controller.dart';
import 'package:zad/shared/market/application/shown_currency.dart';

/// The card, or nothing while no deposit is waiting for an answer.
class SalaryAskCard extends ConsumerStatefulWidget {
  /// Creates the card.
  const new({super.key});

  @override
  ConsumerState<SalaryAskCard> createState() => _SalaryAskCardState();
}

class _SalaryAskCardState extends ConsumerState<SalaryAskCard> {
  bool _busy = false;

  Future<void> _answer(SalaryAsk ask, {required bool yes}) async {
    setState(() => _busy = true);
    final l = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final ok = await ref.read(salaryAnswerProvider)(ask.id, yes: yes);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!ok || yes) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(ok ? l.salaryAskDone('${ask.day}') : l.salaryAskFailed),
        ),
      );
    }
    if (!ok) return;
    ref.invalidate(salaryAskProvider);
    if (yes) {
      await ref.read(budgetControllerProvider.notifier).refresh(force: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ask = ref.watch(salaryAskProvider).value;
    if (ask == null) return const SizedBox.shrink();
    final l = context.l10n;
    final amount =
        '${NumberFormat('#,##0.##', 'en').format(ask.amount)} '
                '${ref.watch(shownCurrencyProvider)}'
            .trim();
    return ZadCard(
      key: const ValueKey<String>('salary-ask'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(l.salaryAskTitle(amount), style: ZadType.titleMedium),
          const SizedBox(height: ZadSpacing.xs),
          Text(
            l.salaryAskBody('${ask.day}'),
            style: ZadType.bodyMedium.copyWith(color: ZadColors.inkMuted),
          ),
          const SizedBox(height: ZadSpacing.md),
          Row(
            children: <Widget>[
              // Theme buttons have infinite min width: Row needs Expanded.
              Expanded(
                child: FilledButton(
                  key: const ValueKey<String>('salary-yes'),
                  onPressed: _busy ? null : () => _answer(ask, yes: true),
                  child: Text(l.salaryAskYes, textAlign: TextAlign.center),
                ),
              ),
              const SizedBox(width: ZadSpacing.md),
              Expanded(
                child: TextButton(
                  key: const ValueKey<String>('salary-no'),
                  onPressed: _busy ? null : () => _answer(ask, yes: false),
                  child: Text(l.salaryAskNo, textAlign: TextAlign.center),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
