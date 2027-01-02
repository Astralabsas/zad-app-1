/// «ده المرتب؟»: the question the server raises when a salary-sized bank
/// deposit lands (`salary_cycle` in `zad_voice_moments`), and its answer.
/// Telegram shows the same question; whichever is answered first counts.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/shared/budget/application/budget_controller.dart';

/// An open question: the deposit and the day the month would start on.
typedef SalaryAsk = ({String id, double amount, int day});

/// Reads an open question from a `zad_voice_moments` row.
SalaryAsk? parseSalaryAsk(Object? row) => switch (row) {
  {
    'id': final String id,
    'facts':
        {'amount': final num amount, 'day': final num day} &&
        final Map<dynamic, dynamic> facts,
  }
      when facts['answer'] == null =>
    (id: id, amount: amount.toDouble(), day: day.toInt()),
  _ => null,
};

/// The open question of the last three days, or null. Asked again whenever the
/// server's budget figures change, so it shows right after a deposit is logged.
final FutureProvider<SalaryAsk?> salaryAskProvider =
    FutureProvider.autoDispose<SalaryAsk?>((ref) async {
      ref.watch(budgetControllerProvider.select((v) => v.snapshot?.computedAt));
      try {
        final rows = await ref
            .watch(supabaseClientProvider)
            .from('zad_voice_moments')
            .select('id, facts')
            .eq('moment', 'salary_cycle')
            .gte(
              'created_at',
              ref
                  .read(nowProvider)()
                  .toUtc()
                  .subtract(const Duration(days: 3))
                  .toIso8601String(),
            )
            .order('created_at', ascending: false)
            .limit(1);
        return rows.isEmpty ? null : parseSalaryAsk(rows.first);
      } on Object catch (e) {
        debugPrint('salary question skipped: $e');
        return null;
      }
    });

/// Sends the answer; false when it did not reach the server.
final salaryAnswerProvider =
    Provider<Future<bool> Function(String id, {required bool yes})>(
      (ref) => (id, {required yes}) async {
        try {
          final r = await ref
              .read(supabaseClientProvider)
              .rpc<dynamic>(
                'zad_answer_salary_cycle',
                params: <String, dynamic>{'p_moment': id, 'p_yes': yes},
              );
          return r is Map && r['ok'] == true;
        } on Object catch (e) {
          debugPrint('salary answer failed: $e');
          return false;
        }
      },
    );
