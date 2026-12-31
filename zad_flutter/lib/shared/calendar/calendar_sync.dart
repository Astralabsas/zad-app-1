/// L3: the phone's calendar, next 14 days, copied to Zad's server as
/// appointments (source `calendar`) so reminders and clash checks see them.
/// Off by default; asked with a disclosure; turning it off deletes the copy.
library;

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:zad/core/data/edge_client.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/shared/calendar/calendar_disclosure.dart';

/// Device flag: the switch is on (value `1`).
const String kCalendarOnKey = 'calendar_sync_on';

/// Device flag: when the switch was turned on (ISO, UTC); sent with every sync
/// so turning it on again after an off starts fresh on the server.
const String kCalendarEpochKey = 'calendar_sync_epoch';

/// Device flag: when the last good sync ran (ISO, UTC).
const String kCalendarLastKey = 'calendar_sync_at';

/// At most one sync in this long.
const Duration kCalendarEvery = Duration(hours: 6);

/// Whether a sync is due: never ran, or the last one is old enough.
bool calendarSyncDue(DateTime? last, DateTime now) =>
    last == null || now.difference(last) >= kCalendarEvery;

/// Channel rows (`ref`, `title`, `begin` ms, `location`) as the server's
/// `calendar_sync` events; rows without a ref or a time are dropped.
List<Map<String, Object?>> calendarEventsPayload(List<Object?> rows) =>
    <Map<String, Object?>>[
      for (final r in rows)
        if (r is Map && r['ref'] is String && r['begin'] is num)
          <String, Object?>{
            'ref': r['ref'],
            'title': (r['title'] as String?) ?? '',
            'starts_at': (r['begin']! as num).toInt(),
            if (r['location'] is String) 'location': r['location'],
          },
    ];

/// The device calendar; null when the permission is missing or it failed.
typedef CalendarRows = Future<List<Object?>?> Function(int days);

/// The `calendar_sync` body: the epoch always, then the events or `forget`.
Map<String, Object?> calendarBody(
  String epoch, {
  List<Map<String, Object?>>? events,
  bool forget = false,
}) => <String, Object?>{
  'epoch': epoch,
  'events': ?events,
  if (forget) 'forget': true,
};

/// The real channel. A test replaces it.
final Provider<CalendarRows> calendarRowsProvider = Provider<CalendarRows>(
  (ref) => (days) async {
    try {
      return await const MethodChannel(
        'zad/calendar',
      ).invokeListMethod<Object?>('upcoming', <String, Object?>{'days': days});
    } on Object {
      return null;
    }
  },
);

/// Whether the phone lets Zad read the calendar: `granted`, `denied`, or
/// `blocked` (it no longer asks). [ask] opens the system dialog.
typedef CalendarAccess = Future<String> Function({required bool ask});

/// The real question. permission_handler refuses the calendar without asking
/// unless the app may also write to it, and Zad only reads. A test replaces it.
final Provider<CalendarAccess> calendarAccessProvider =
    Provider<CalendarAccess>(
      (ref) =>
          ({required ask}) async =>
              await const MethodChannel('zad/calendar')
                  .invokeMethod<String>(ask ? 'request' : 'access') ??
              'denied',
    );

/// Sends a body to the server's `calendar_sync`. A test replaces it.
final Provider<Future<void> Function(Map<String, Object?>)>
calendarPostProvider = Provider<Future<void> Function(Map<String, Object?>)>(
  (ref) => (body) async {
    await invokeEdge(
      ref.read(supabaseClientProvider),
      'zad-brain',
      body: <String, Object?>{'action': 'calendar_sync', ...body},
    );
  },
);

/// The switch and the sync.
class CalendarSync {
  /// Creates it over the container's reads.
  new(this._ref);
  final Ref _ref;

  /// Whether the switch is on.
  bool get isOn =>
      _ref.read(localStoreProvider).device.get(kCalendarOnKey) == '1';

  /// Disclosure, then the system dialog; the switch turns on only after both
  /// say yes. Syncs right away.
  Future<bool> enable(BuildContext context) async {
    if (!await discloseCalendar(context)) {
      return false;
    }
    final access = await _ref.read(calendarAccessProvider)(ask: true);
    if (access != 'granted') {
      // The phone shows no dialog any more: its settings page is the only way.
      if (access == 'blocked') await openAppSettings();
      return false;
    }
    final device = _ref.read(localStoreProvider).device;
    await device.put(
      kCalendarEpochKey,
      DateTime.now().toUtc().toIso8601String(),
    );
    await device.put(kCalendarOnKey, '1');
    // The switch is on now; copying many events must not hold the button.
    unawaited(sync(force: true));
    return true;
  }

  /// Switch off: the server deletes what it copied.
  Future<void> disable() async {
    final device = _ref.read(localStoreProvider).device;
    final epoch = device.get(kCalendarEpochKey);
    await device.delete(kCalendarOnKey);
    await device.delete(kCalendarEpochKey);
    await device.delete(kCalendarLastKey);
    if (epoch != null) {
      await _forget(epoch);
    }
  }

  /// Copies the next 14 days when the switch is on and the last sync is old
  /// enough (or [force]). Permission taken away in settings counts as off.
  Future<void> sync({bool force = false}) async {
    if (!isOn) {
      return;
    }
    final device = _ref.read(localStoreProvider).device;
    final now = DateTime.now().toUtc();
    final last = DateTime.tryParse(device.get(kCalendarLastKey) ?? '');
    if (!force && !calendarSyncDue(last, now)) {
      return;
    }
    final rows = await _ref.read(calendarRowsProvider)(14);
    if (rows == null) {
      // Only a permission taken away turns it off; a failed read just waits.
      if (await _ref.read(calendarAccessProvider)(ask: false) != 'granted') {
        await disable();
      }
      return;
    }
    try {
      await _ref.read(calendarPostProvider)(
        calendarBody(
          device.get(kCalendarEpochKey) ?? '',
          events: calendarEventsPayload(rows),
        ),
      );
      await device.put(kCalendarLastKey, now.toIso8601String());
    } on Object catch (e) {
      debugPrint('calendar_sync failed: $e');
    }
  }

  Future<void> _forget(String epoch) async {
    try {
      await _ref.read(calendarPostProvider)(calendarBody(epoch, forget: true));
    } on Object catch (e) {
      debugPrint('calendar forget failed: $e');
    }
  }
}

/// The sync, by `ref.read(calendarSyncProvider)`.
final Provider<CalendarSync> calendarSyncProvider = Provider<CalendarSync>(
  CalendarSync.new,
);

/// Syncs on open and on every resume (the 6 hour throttle is inside).
final Provider<void> calendarSyncWatcherProvider = Provider<void>((ref) {
  void check() => unawaited(ref.read(calendarSyncProvider).sync());
  final lifecycle = AppLifecycleListener(onResume: check);
  ref.onDispose(lifecycle.dispose);
  scheduleMicrotask(check);
});
