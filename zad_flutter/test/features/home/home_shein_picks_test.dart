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
  'web_url': 'https://www.shein.com/p/$id',
  'app_url': 'sheinlink://shein.com/p/$id',
};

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
        launch: (u, m) async {
          seen.add('$u');
          return true;
        },
      );
      expect(seen, <String>['sheinlink://shein.com/p/1']);
    });

    test('falls back to the web link when the app is missing', () async {
      final seen = <String>[];
      await openSheinPick(
        pick,
        launch: (u, m) async {
          seen.add('$u');
          return u.scheme == 'https';
        },
      );
      expect(seen, <String>[
        'sheinlink://shein.com/p/1',
        'https://www.shein.com/p/1',
      ]);
    });

    test('falls back when the app launch throws', () async {
      final seen = <String>[];
      await openSheinPick(
        pick,
        launch: (u, m) async {
          seen.add('$u');
          if (u.scheme != 'https') throw Exception('no app');
          return true;
        },
      );
      expect(seen.last, 'https://www.shein.com/p/1');
    });

    test('every launch is externalApplication, never in-app', () async {
      final modes = <LaunchMode>[];
      await openSheinPick(
        pick,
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
