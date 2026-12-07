// 7.8 owner rules, kept as guards: presence relies on the home Wi-Fi and on
// the app being open (foreground). Nothing reads the location in the
// background for it, and the context stamp never carries who is home.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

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
}
