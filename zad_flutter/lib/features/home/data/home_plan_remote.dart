/// The family's open plan, read from zad-brain's `home_plan`.
///
/// The server decides what is in it and words every line; this only parses.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/edge_client.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/shared/errands/data/errand_inbox.dart';

/// How one plan line stands as the server said it: open, waiting, done,
/// partial, not_yet or cant, and for a cant what to do about it.
class PlanLineState {
  /// Creates the state.
  const new(this.state, this.alt);

  /// The server's word for the state.
  final String state;

  /// What to do about a line that could not be taken; never why.
  final String? alt;
}

Map<String, PlanLineState> _lineState(
  Map<dynamic, dynamic> v,
  String line,
) => <String, PlanLineState>{
  if (v['state'] case final String state)
    line: PlanLineState(state, v['alt'] is String ? v['alt'] as String : null),
};

/// The plan as the home card draws it.
class HomePlan {
  /// Creates the plan.
  const new({
    required this.attention,
    required this.left,
    required this.set,
    required this.done,
    required this.doneCount,
    required this.money,
    required this.more,
    this.states = const <String, PlanLineState>{},
  });

  /// Needs looking at now.
  final List<String> attention;

  /// Still to do.
  final List<String> left;

  /// Arranged.
  final List<String> set;

  /// Finished, as far as the server sent them.
  final List<String> done;

  /// How many are finished, the cut ones included.
  final int doneCount;

  /// The money sentence, if there is one.
  final String? money;

  /// How many lines the server cut from all the lists.
  final int more;

  /// How a line stands, by the line as sent; empty from an older server.
  final Map<String, PlanLineState> states;

  /// The plan in a `home_plan` answer, or null when there is none.
  static HomePlan? tryParse(Object? data) {
    if (data is! Map || data['ok'] != true) return null;
    final plan = data['plan'];
    if (plan is! Map) return null;
    List<String> lines(String key) => <String>[
      if (plan[key] case final List<dynamic> raw) ...raw.whereType<String>(),
    ];
    final done = lines('done');
    return HomePlan(
      attention: lines('attention'),
      left: lines('left'),
      set: lines('set'),
      done: done,
      doneCount: plan['done_count'] is int
          ? plan['done_count'] as int
          : done.length,
      money: plan['money'] is String ? plan['money'] as String : null,
      more: plan['more'] is int ? plan['more'] as int : 0,
      states: <String, PlanLineState>{
        if (plan['states'] case final Map<dynamic, dynamic> raw)
          for (final e in raw.entries)
            if (e.key is String && e.value is Map<dynamic, dynamic>)
              ..._lineState(e.value as Map<dynamic, dynamic>, e.key as String),
      },
    );
  }
}

/// The member's plan; null when there is none or on any failure. Asked again
/// after a family request is answered.
final FutureProvider<HomePlan?> homePlanProvider =
    FutureProvider.autoDispose<HomePlan?>((ref) async {
      // Every answer re-reads the inbox; the plan follows it.
      ref.watch(errandInboxProvider.future).ignore();
      try {
        final response = await invokeEdge(
          ref.watch(supabaseClientProvider),
          'zad-brain',
          body: <String, dynamic>{'action': 'home_plan'},
        );
        return HomePlan.tryParse(response.data);
      } on Object catch (e) {
        debugPrint('home plan skipped: $e');
        return null;
      }
    });
