// «تسوق من SHEIN» on home: shows the server's picks for any account country,
// hides itself when the RPC fails, is empty or says ok:false, and opens the
// app link first with the web link as the fallback.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/features/home/presentation/home_shein_strip.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';
import 'package:zad/shared/worlds/application/world_views.dart';

import '../../support/quiet_household.dart';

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
  Future<List<String>> pump(
    WidgetTester tester,
    Future<Object?> Function(String, Map<String, dynamic>?) rpc, {
    String country = 'EG',
  }) async {
    final opened = <String>[];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...quietHouseholdOverrides,
          accountCountryProvider.overrideWithValue(country),
          worldRpcProvider.overrideWithValue(rpc),
          sheinOpenerProvider.overrideWithValue(
            (pick) async => opened.add(pick.appUrl),
          ),
        ],
        child: MaterialApp(
          theme: ZadTheme.light(),
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(body: HomeSheinStrip()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return opened;
  }

  testWidgets('shows the picks for an Egyptian account', (tester) async {
    Map<String, dynamic>? asked;
    String? fn;
    final opened = await pump(tester, (f, p) async {
      fn = f;
      asked = p;
      return <String, Object?>{
        'ok': true,
        'country': 'EG',
        'items': [_item('1', 'trending'), _item('2', 'needed')],
      };
    });
    expect(fn, 'zad_shein_picks');
    expect(asked, <String, dynamic>{'p_limit': kSheinPicksAsked});
    expect(find.text('تسوق من SHEIN'), findsOneWidget);
    expect(find.text('فستان 1'), findsOneWidget);
    expect(find.text('فستان 2'), findsOneWidget);
    expect(find.text('99 EGP'), findsNWidgets(2));
    expect(find.text('رائج'), findsOneWidget);
    expect(find.text('تحتاجه'), findsOneWidget);

    final button = find.text('عرض المنتج').first;
    expect(
      tester
          .getSize(
            find.ancestor(of: button, matching: find.byType(FilledButton)),
          )
          .height,
      greaterThanOrEqualTo(44),
    );
    await tester.tap(button);
    expect(opened, <String>['sheinlink://shein.com/p/1']);
  });

  for (final c in <String>['SA', 'TR']) {
    testWidgets('also shows for $c', (tester) async {
      await pump(
        tester,
        (f, p) async => <String, Object?>{
          'ok': true,
          'country': c,
          'items': [_item('1', 'trending')],
        },
        country: c,
      );
      expect(find.text('فستان 1'), findsOneWidget);
    });
  }

  for (final entry in <String, Future<Object?> Function()>{
    'failure': () async => throw Exception('down'),
    'ok false': () async => <String, Object?>{'ok': false},
    'empty': () async => <String, Object?>{
      'ok': true,
      'country': 'EG',
      'items': <Object?>[],
    },
  }.entries) {
    testWidgets('hidden on ${entry.key}', (tester) async {
      await pump(tester, (f, p) => entry.value());
      expect(find.text('تسوق من SHEIN'), findsNothing);
      expect(find.byType(FilledButton), findsNothing);
    });
  }

  testWidgets('a pick with no picture is not shown', (tester) async {
    await pump(
      tester,
      (f, p) async => <String, Object?>{
        'ok': true,
        'country': 'EG',
        'items': [
          {..._item('1', 'trending'), 'image_url': ''},
          _item('2', 'needed'),
        ],
      },
    );
    expect(find.text('فستان 1'), findsNothing);
    expect(find.text('فستان 2'), findsOneWidget);
  });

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
