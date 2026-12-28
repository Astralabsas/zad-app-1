// 7.8 owner rules, kept as guards: presence relies on the home Wi-Fi and on
// the app being open (foreground). Nothing reads the location in the
// background for it, and the context stamp never carries who is home.

import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/shared/presence/application/presence_controller.dart';
import 'package:zad/shared/presence/data/presence_remote.dart';
import 'package:zad/shared/presence/domain/presence.dart';

class _FakePresenceHost implements PresenceHost {
  @override
  Future<({bool wifi, String? bssid})> wifi() async =>
      (wifi: false, bssid: null);

  @override
  Future<void> watch({required bool on}) async {}
}

class _CountingPresenceRemote implements PresenceRemote {
  int viewCalls = 0;
  Completer<PresenceView>? gate;

  static const PresenceView _view = (
    eligible: false,
    share: false,
    state: Whereabouts.unknown,
    source: null,
    updatedAt: null,
    isHead: false,
    wifi: null,
    members: <HomeMember>[],
  );

  @override
  Future<PresenceView> view() async {
    viewCalls++;
    final pending = gate;
    if (pending != null) return await pending.future;
    return _view;
  }

  @override
  Future<void> share({required bool on}) async {}

  @override
  Future<void> set(Whereabouts state, String source) async {}

  @override
  Future<void> saveWifi({required String salt, required String hash}) async {}
}

final _checkRunnerProvider = Provider<Future<void> Function({bool force})>(
  (ref) =>
      ({force = false}) => checkPresence(ref, force: force),
);

String _read(String path) => File(path).readAsStringSync();

void main() {
  test('the background Wi-Fi check reads no location at all', () {
    final kt = _read(
      'packages/zad_geofence/android/src/main/kotlin/com/aistudio/zad/geofence/Presence.kt',
    );
    for (final banned in <String>[
      'LocationServices',
      'FusedLocation',
      'LocationManager',
      'requestLocationUpdates',
      'getCurrentLocation',
      'ACCESS_BACKGROUND_LOCATION',
    ]) {
      expect(kt.contains(banned), isFalse, reason: 'Presence.kt uses $banned');
    }
  });

  test('presence checks run only while the app is in the foreground', () {
    final dart = _read(
      'lib/shared/presence/application/presence_controller.dart',
    );
    expect(dart, contains('AppLifecycleState.resumed'));
    expect(dart, contains('Foreground only'));
    // The only place a fix is read for presence is the foreground helper.
    expect(RegExp(r'location\.current\(\)').allMatches(dart).length, 1);
    expect(dart, isNot(contains('Workmanager')));
    expect(dart, isNot(contains('getPositionStream')));
  });

  test('the presence module never starts a location stream or service', () {
    for (final f in Directory(
      'lib/shared/presence',
    ).listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final src = f.readAsStringSync();
      expect(src, isNot(contains('getPositionStream')), reason: f.path);
      expect(src, isNot(contains('requestAlways')), reason: f.path);
      expect(src, isNot(contains('locationAlways')), reason: f.path);
    }
  });

  test('presence coalesces concurrent checks, skips within 30s, '
      'and forces on demand', () async {
    var now = DateTime.utc(2026, 12, 28, 12);
    final remote = _CountingPresenceRemote()..gate = Completer<PresenceView>();
    final container = ProviderContainer(
      overrides: [
        nowProvider.overrideWithValue(() => now),
        presenceHostProvider.overrideWithValue(_FakePresenceHost()),
        presenceRemoteProvider.overrideWithValue(remote),
      ],
    );
    addTearDown(container.dispose);
    final run = container.read(_checkRunnerProvider);

    // Two listeners firing at the same moment share one request.
    final first = run();
    final second = run();
    expect(remote.viewCalls, 1);
    // The wifi changed meanwhile: that check does not settle for the old one.
    final moved = run(force: true);
    expect(remote.viewCalls, 2);
    remote.gate!.complete(_CountingPresenceRemote._view);
    await Future.wait(<Future<void>>[first, second, moved]);
    remote.gate = null;
    expect(remote.viewCalls, 2);

    // A resume 5 seconds later does not read again.
    now = now.add(const Duration(seconds: 5));
    await run();
    expect(remote.viewCalls, 2);

    // Forced refresh (pull to refresh) and invalidated view read at once.
    await run(force: true);
    expect(remote.viewCalls, 3);
    container.invalidate(presenceViewProvider);
    await container.read(presenceViewProvider.future);
    expect(remote.viewCalls, 4);

    // After 30 seconds, an automatic resume reads again.
    now = now.add(const Duration(seconds: 30));
    await run();
    expect(remote.viewCalls, 5);
  });
}
