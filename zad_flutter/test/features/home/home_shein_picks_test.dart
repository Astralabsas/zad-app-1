// «تسوق من SHEIN» on home: shows the server's picks for any account country,
// hides itself when the RPC fails, is empty or says ok:false, and opens the
// app link first with the web link as the fallback.

import 'package:flutter_test/flutter_test.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:zad/features/home/presentation/home_shein_strip.dart';

Map<String, Object?> _item(String id, String reason) => <String, Object?>{
  'id': id,
  'title': 'فستان $id',
  'image_url': 'https://img.shein.com/$id.jpg',
  'price': '99',
  'currency': 'EGP',
  'reason': reason,
  'web_url': 'https://go.example.com/p/$id',
  'app_url': 'https://onelink.shein.com/1/a$id',
};

const String _app = 'https://onelink.shein.com/1/a1';
const String _web = 'https://go.example.com/p/1';

// The SHEIN app channel is not there in these tests.
Future<bool> _noApp(String url) async => false;

void main() {
  test('SheinPick drops rows with nothing to open', () {
    expect(SheinPick.fromJson(<String, Object?>{'title': 'x'}), isNull);
    expect(SheinPick.fromJson(_item('1', 'needed')), isNotNull);
  });

  group('openSheinPick', () {
    final pick = SheinPick.fromJson(_item('1', 'needed'))!;

    test('opens the app link and stops there', () async {
      final seen = <String>[];
      await openSheinPick(
        pick,
        openApp: _noApp,
        launch: (u, m) async {
          seen.add('$u');
          return true;
        },
      );
      expect(seen, <String>[_app]);
    });

    test('falls back to the web link when the app is missing', () async {
      final seen = <String>[];
      await openSheinPick(
        pick,
        openApp: _noApp,
        launch: (u, m) async {
          seen.add('$u');
          return '$u' == _web;
        },
      );
      expect(seen, <String>[_app, _web]);
    });

    test('falls back when the app launch throws', () async {
      final seen = <String>[];
      await openSheinPick(
        pick,
        openApp: _noApp,
        launch: (u, m) async {
          seen.add('$u');
          if ('$u' == _app) throw Exception('no app');
          return true;
        },
      );
      expect(seen.last, _web);
    });

    test('every launch is externalApplication, never in-app', () async {
      final modes = <LaunchMode>[];
      await openSheinPick(
        pick,
        openApp: _noApp,
        launch: (u, m) async {
          modes.add(m);
          return false; // app and web both refuse: both are tried
        },
      );
      expect(modes, <LaunchMode>[
        LaunchMode.externalApplication,
        LaunchMode.externalApplication,
      ]);
      expect(modes, isNot(contains(LaunchMode.inAppBrowserView)));
      expect(modes, isNot(contains(LaunchMode.inAppWebView)));
    });
  });
}
