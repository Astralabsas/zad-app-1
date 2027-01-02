/// The family day plan card's data, read from zad-brain's `day_plan_card`
/// and answered with `day_plan_apply`. The server words everything.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:zad/core/data/edge_client.dart';
import 'package:zad/core/data/providers.dart';

/// One option of the plan.
class DayPlanOption {
  /// Creates it.
  const new({required this.label, required this.recommended, this.detail = ''});

  /// What it is.
  final String label;

  /// Cost and time, as the server joined them.
  final String detail;

  /// The one the server suggests.
  final bool recommended;
}

/// The card as the server sent it.
class DayPlanCard {
  /// Creates it.
  const new({
    required this.day,
    required this.conflicts,
    required this.locked,
    this.planKey,
    this.options = const <DayPlanOption>[],
    this.reason = '',
    this.applied = false,
  });

  /// The day asked about.
  final String day;

  /// Always shown, free.
  final List<String> conflicts;

  /// The package is used up: conflicts only.
  final bool locked;

  /// Echoed back on apply; null without a plan.
  final String? planKey;

  /// The options, in the server's order.
  final List<DayPlanOption> options;

  /// Why this plan.
  final String reason;

  /// Already agreed.
  final bool applied;

  /// Whether there is a plan to show.
  bool get hasPlan => planKey != null;

  /// The card in an answer, or null for `ok:false` or an empty card.
  static DayPlanCard? tryParse(Object? data) {
    if (data is! Map || data['ok'] != true) return null;
    final conflicts = <String>[
      if (data['conflicts'] case final List<dynamic> c)
        ...c.whereType<String>(),
    ];
    final plan = data['plan'];
    String? key;
    var options = <DayPlanOption>[];
    var reason = '';
    var applied = false;
    if (plan is Map && plan['plan_key'] is String) {
      key = plan['plan_key'] as String;
      reason = plan['reason'] is String ? plan['reason'] as String : '';
      applied = plan['applied'] == true;
      options = <DayPlanOption>[
        if (plan['options'] case final List<dynamic> raw)
          for (final o in raw.whereType<Map<dynamic, dynamic>>())
            if (o['label'] is String)
              DayPlanOption(
                label: o['label'] as String,
                detail: <Object?>[
                  o['cost_text'],
                  o['time_span'],
                ].whereType<String>().where((s) => s.isNotEmpty).join(' · '),
                recommended: o['recommended'] == true,
              ),
      ];
    }
    if (conflicts.isEmpty && key == null) return null;
    return DayPlanCard(
      day: data['day'] is String ? data['day'] as String : '',
      conflicts: conflicts,
      locked: data['locked'] == true,
      planKey: key,
      options: options,
      reason: reason,
      applied: applied,
    );
  }
}

/// Which day the card shows: false is today (the default), true tomorrow.
final NotifierProvider<DayPlanTomorrow, bool> dayPlanTomorrowProvider =
    NotifierProvider.autoDispose<DayPlanTomorrow, bool>(DayPlanTomorrow.new);

/// The choice behind [dayPlanTomorrowProvider].
class DayPlanTomorrow extends Notifier<bool> {
  @override
  bool build() => false;

  /// True shows tomorrow.
  bool get tomorrow => state;

  set tomorrow(bool value) => state = value;
}

/// The day key zad-brain takes: `YYYY-MM-DD`.
String dayPlanDayKey(DateTime day) => DateFormat('yyyy-MM-dd').format(day);

/// The card; null when there is none or on any failure.
final FutureProvider<DayPlanCard?> dayPlanCardProvider =
    FutureProvider.autoDispose<DayPlanCard?>((ref) async {
      final tomorrow = ref.watch(dayPlanTomorrowProvider);
      final now = DateTime.now();
      try {
        final response = await invokeEdge(
          ref.watch(supabaseClientProvider),
          'zad-brain',
          body: <String, dynamic>{
            'action': 'day_plan_card',
            // No day sent = today, exactly as before the switch existed.
            if (tomorrow)
              'day': dayPlanDayKey(DateTime(now.year, now.month, now.day + 1)),
          },
        );
        return DayPlanCard.tryParse(response.data);
      } on Object catch (e) {
        debugPrint('day plan card skipped: $e');
        return null;
      }
    });

/// An apply answer as (reply, error); `ok` not true with no `error` is a
/// refusal, never a success.
@visibleForTesting
({String? reply, String? error}) dayPlanApplyResult(Object? d) {
  if (d is Map && d['ok'] == true) {
    return (
      reply: d['reply'] is String ? d['reply'] as String : null,
      error: null,
    );
  }
  return (
    reply: null,
    error: d is Map ? (d['error']?.toString() ?? 'failed') : 'failed',
  );
}

/// Agrees to option [index] (1-based). `error` is the server's word
/// ('locked', 'plan_changed') or 'failed'; null when it went through.
Future<({String? reply, String? error})> applyDayPlan(
  WidgetRef ref,
  DayPlanCard card,
  int index,
) async {
  try {
    final response = await invokeEdge(
      ref.read(supabaseClientProvider),
      'zad-brain',
      body: <String, dynamic>{
        'action': 'day_plan_apply',
        'day': card.day,
        'plan_key': card.planKey,
        'option_index': index,
      },
    );
    return dayPlanApplyResult(response.data);
  } on Object catch (e) {
    debugPrint('day plan apply failed: $e');
    return (reply: null, error: 'failed');
  }
}
