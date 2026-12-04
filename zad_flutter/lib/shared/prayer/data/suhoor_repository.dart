/// The household's suhoor time and the member's own data for a sleep plan.
/// Nothing about location is read or sent here; the one derived value, Fajr
/// rounded to a quarter, goes only with an adult's family check.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/commit_my_intent.dart';
import 'package:zad/core/data/edge_client.dart';
import 'package:zad/core/data/providers.dart';

const String _timeKey = 'prayer_household_suhoor';

/// Minutes after midnight from `HH:MM[:SS]`.
int? clockMinutes(Object? value) {
  final parts = '$value'.split(':');
  if (value == null || parts.length < 2) return null;
  final h = int.tryParse(parts[0]);
  final m = int.tryParse(parts[1]);
  return h == null || m == null ? null : h * 60 + m;
}

/// `HH:MM` from minutes after midnight.
String clockText(int minutes) =>
    '${'${minutes ~/ 60 % 24}'.padLeft(2, '0')}:'
    '${'${minutes % 60}'.padLeft(2, '0')}';

/// What the server says suits the family: names only, never why.
typedef SuhoorFit = ({
  Map<int, List<String>> notSuited,
  int? suggested,
  int unknown,
});

/// Reads `zad_suhoor_fit`'s answer.
SuhoorFit? suhoorFitFrom(Object? answer) {
  if (answer is! Map || answer['ok'] != true) return null;
  return (
    notSuited: <int, List<String>>{
      for (final o in (answer['options'] as List? ?? const <Object?>[]))
        if (o is Map)
          if (clockMinutes(o['time']) case final int t)
            t: <String>[for (final n in o['not_suited'] as List) '$n'],
    },
    suggested: clockMinutes(answer['suggested']),
    unknown: (answer['unknown'] as num?)?.toInt() ?? 0,
  );
}

/// Reads and writes around suhoor.
class SuhoorRepository {
  /// Wraps a provider container's reader.
  new(this._ref);

  final Ref _ref;

  /// The household time last read on this phone.
  int? cachedHouseholdTime() =>
      clockMinutes(_ref.read(localStoreProvider).device.get(_timeKey));

  /// Reads the household time (RLS shows only one's own family); offline
  /// keeps the cached one.
  Future<int?> refreshHouseholdTime() async {
    try {
      final rows = await _ref
          .read(supabaseClientProvider)
          .from('family_suhoor')
          .select('suhoor_time')
          .limit(1);
      final device = _ref.read(localStoreProvider).device;
      if (rows.isEmpty) {
        await device.delete(_timeKey);
      } else {
        await device.put(_timeKey, '${rows.first['suhoor_time']}');
      }
    } on Object catch (e) {
      debugPrint('suhoor time read failed: $e');
    }
    return cachedHouseholdTime();
  }

  /// Sets the household time, through the door.
  Future<void> setHouseholdTime(int minutes) async {
    await commitMyIntent(
      _ref.read(supabaseClientProvider),
      kind: 'suhoor.time_set',
      clientEventId: 'suhoor:${newTraceId()}',
      payload: <String, dynamic>{'time': clockText(minutes)},
    );
    await _ref
        .read(localStoreProvider)
        .device
        .put(_timeKey, clockText(minutes));
  }

  /// Which candidate times do not suit whom, for [day]'s Fajr.
  Future<SuhoorFit?> fit(DateTime day, int fajr) async {
    final answer = await _ref
        .read(supabaseClientProvider)
        .rpc<dynamic>(
          'zad_suhoor_fit',
          params: <String, dynamic>{
            'p_day': day.toIso8601String().substring(0, 10),
            'p_fajr': clockText(fajr - fajr % 15),
          },
        );
    return suhoorFitFrom(answer);
  }

  /// The member's own usual bed and wake times, when they shared them.
  Future<({int bed, int wake})?> sleepWindow() async {
    final uid = _ref.read(signedInUserIdProvider)();
    if (uid == null) return null;
    final row = await _ref
        .read(supabaseClientProvider)
        .from('zad_users')
        .select('sleep_bed,sleep_wake')
        .eq('id', uid)
        .maybeSingle();
    final bed = clockMinutes(row?['sleep_bed']);
    final wake = clockMinutes(row?['sleep_wake']);
    return bed == null || wake == null ? null : (bed: bed, wake: wake);
  }

  /// The member says when they sleep. False when the server's range refuses.
  Future<bool> saveSleepWindow(int bed, int wake) async {
    final answer = await _ref
        .read(supabaseClientProvider)
        .rpc<dynamic>(
          'zad_set_sleep_window',
          params: <String, dynamic>{
            'p_bed': clockText(bed),
            'p_wake': clockText(wake),
            'p_nights': null,
            'p_source': 'manual',
          },
        );
    return answer is Map && answer['ok'] == true;
  }

  /// The member's first fixed thing on [day] before noon: a school class
  /// ([memberId]'s own timetable) or a one-off appointment. [localOf] puts an
  /// instant on the account's clock.
  Future<int?> firstBusy(
    DateTime day, {
    required String? memberId,
    required DateTime Function(DateTime) localOf,
  }) async {
    final client = _ref.read(supabaseClientProvider);
    final uid = _ref.read(signedInUserIdProvider)();
    final starts = <int>[];
    if (memberId != null) {
      final rows = await client
          .from('family_school_timetable')
          .select('starts_at')
          .eq('member_id', memberId)
          .eq('weekday', day.weekday);
      for (final r in rows) {
        if (clockMinutes(r['starts_at']) case final int m) starts.add(m);
      }
    }
    if (uid != null) {
      final rows = await client
          .from('zad_appointments')
          .select('starts_at')
          .eq('user_id', uid)
          .eq('status', 'upcoming')
          .gte(
            'starts_at',
            day.subtract(const Duration(days: 1)).toIso8601String(),
          )
          .lt('starts_at', day.add(const Duration(days: 2)).toIso8601String());
      for (final r in rows) {
        final at = DateTime.tryParse('${r['starts_at']}');
        if (at == null) continue;
        final local = localOf(at);
        if (local.day == day.day) starts.add(local.hour * 60 + local.minute);
      }
    }
    final morning = starts.where((m) => m >= 5 * 60 && m < 12 * 60).toList()
      ..sort();
    return morning.firstOrNull;
  }
}

/// The repository.
final suhoorRepositoryProvider = Provider<SuhoorRepository>(
  SuhoorRepository.new,
);
