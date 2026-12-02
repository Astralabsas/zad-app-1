/// The brain's rescue plan (E28-3), read from zad-brain's `rescue_plan`.
///
/// The server decides whether there is a crisis and orders the payments; this
/// only parses. A suggestion: nothing here writes or pays anything.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/edge_client.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/shared/budget/application/budget_controller.dart';

/// One payment in the plan.
typedef RescueItem = ({String name, double amount});

/// The three lists and what is missing.
class RescuePlan {
  /// Creates the plan.
  const new({
    required this.payNow,
    required this.defer,
    required this.uncovered,
    required this.shortfall,
  });

  /// Pay these first.
  final List<RescueItem> payNow;

  /// Suggested to wait.
  final List<RescueItem> defer;

  /// Needs the customer's decision.
  final List<RescueItem> uncovered;

  /// How much the uncovered ones add up to.
  final double shortfall;

  /// The plan in a `rescue_plan` answer, or null when there is none.
  static RescuePlan? tryParse(Object? data) {
    if (data is! Map || data['ok'] != true) return null;
    final plan = data['rescue_plan'];
    if (plan is! Map || plan['crisis'] != true) return null;
    List<RescueItem> items(Object? raw) => <RescueItem>[
      if (raw is List)
        for (final i in raw)
          if (i case {'name': final String name, 'amount': final num amount})
            (name: name, amount: amount.toDouble()),
    ];
    final shortfall = plan['shortfall'];
    return RescuePlan(
      payNow: items(plan['payNow']),
      defer: items(plan['defer']),
      uncovered: items(plan['uncovered']),
      shortfall: shortfall is num ? shortfall.toDouble() : 0,
    );
  }
}

/// The signed-in customer's plan; null when there is none or on any failure.
/// Asked again whenever the server's budget figures change.
final FutureProvider<RescuePlan?> rescuePlanProvider =
    FutureProvider.autoDispose<RescuePlan?>((ref) async {
      try {
        ref.watch(
          budgetControllerProvider.select((v) => v.snapshot?.computedAt),
        );
        final response = await invokeEdge(
          ref.watch(supabaseClientProvider),
          'zad-brain',
          body: <String, dynamic>{'action': 'rescue_plan'},
        );
        return RescuePlan.tryParse(response.data);
      } on Object catch (e) {
        debugPrint('rescue plan skipped: $e');
        return null;
      }
    });
