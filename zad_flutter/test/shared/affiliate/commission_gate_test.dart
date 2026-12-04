// F1: no Amazon or SHEIN link leaves the app without the owner's commission,
// and every app path records its click.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/features/home/presentation/home_shein_strip.dart';
import 'package:zad/features/offers/domain/offers.dart';
import 'package:zad/shared/affiliate/data/affiliate_repository.dart';
import 'package:zad/shared/affiliate/data/shein_app.dart';
import 'package:zad/shared/affiliate/domain/affiliate.dart';
import 'package:zad/shared/alerts/data/push_platform.dart';
import 'package:zad/shared/alerts/domain/push_alert.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';

const String _one = 'https://onelink.shein.com/60/67x9gydalfpz?ismg_ol=1';

void main() {
  test('eg and sa keep the page under our tag', () {
    expect(
      commissionUrl('https://www.amazon.eg/dp/B0CHX3QBCH?tag=x-21', 'SA'),
      'https://www.amazon.eg/dp/B0CHX3QBCH?tag=zad04-21',
    );
  });

  test('a store with no tag becomes a tagged search on our market', () {
    expect(
      commissionUrl('https://www.amazon.com/s?k=milk&tag=x-20', 'EG'),
      'https://www.amazon.eg/s?k=milk&tag=zad04-21',
    );
    expect(
      commissionUrl('https://www.amazon.ae/dp/B0CHX3QBCH', 'AE'),
      'https://www.amazon.sa/s?k=B0CHX3QBCH&tag=zad0b-21',
    );
    expect(
      commissionUrl('https://amzn.to/3abc', 'SA'),
      'https://www.amazon.sa/deals?tag=zad0b-21',
    );
  });

  test('a SHEIN link that did not come from our tables is no link', () {
    expect(commissionUrl('https://ar.shein.com/p-1.html', 'SA'), isNull);
    expect(commissionUrl(_one, 'SA'), isNull);
    expect(safeSourceUrl('https://ar.shein.com/p-1.html'), isNull);
    expect(
      sourceUrlFromData(<String, dynamic>{
        'source_url': 'https://www.amazon.com/dp/B0CHX3QBCH',
      }),
      'https://www.amazon.sa/s?k=B0CHX3QBCH&tag=zad0b-21',
    );
  });

  test('unpaid SHEIN links are not offered', () {
    final mine = notificationOffersFrom(<Map<String, dynamic>>[
      <String, dynamic>{
        'id': 1,
        'store': 'SHEIN',
        'link': 'https://ar.shein.com/p-1.html',
        'expires_at': '2027-01-01',
      },
    ]);
    expect(mine.single.link, isNull);
    final partner = partnerOffersFrom(<Map<String, dynamic>>[
      <String, dynamic>{
        'store': 'SHEIN',
        'click_url': 'https://www.shein.com/x',
        'country_code': 'SA',
      },
    ], country: 'SA');
    expect(partner, isEmpty);
  });

  test("a network's tracking link that carries a shop page stays", () {
    const link = 'https://go.example.com/c?u=https%3A%2F%2Fwww.shein.com%2F';
    final partner = partnerOffersFrom(<Map<String, dynamic>>[
      <String, dynamic>{
        'store': 'SHEIN',
        'click_url': link,
        'country_code': 'SA',
      },
    ], country: 'SA');
    expect(partner.single.link, link);
  });

  test('a SHEIN pick without a link that earns is no pick', () {
    SheinPick? pick(String url) => SheinPick.fromJson(<String, Object?>{
      'id': '1',
      'title': 'x',
      'web_url': url,
      'app_url': url,
    });
    expect(pick('https://www.shein.com/p-1.html'), isNull);
    expect(pick('https://shein.com/p-1.html'), isNull);
    expect(pick('https://onelink.shein.com/broken'), isNull);
    expect(pick('sheinlink://shein.com/p/1'), isNull);
    expect(pick('http://go.example.com/p'), isNull);
    expect(pick(_one)?.webUrl, _one);
    // The owner's template link (`shein_affiliate_url`).
    expect(
      pick('https://go.example.com/?u=https%3A%2F%2Fwww.shein.com')?.appUrl,
      'https://go.example.com/?u=https%3A%2F%2Fwww.shein.com',
    );
  });

  Future<(List<String>, List<String>)> tapLink(
    WidgetTester tester,
    String url,
  ) async {
    final opened = <String>[];
    final clicks = <String>[];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          accountCountryProvider.overrideWithValue('EG'),
          amazonOpenerProvider.overrideWithValue(
            (uri) async => opened.add('$uri'),
          ),
          amazonClickLoggerProvider.overrideWithValue(
            (s) async => clicks.add(s),
          ),
        ],
        child: MaterialApp(
          home: Consumer(
            builder: (context, ref, _) => TextButton(
              onPressed: () =>
                  openAmazonLink(url, ref: ref, sourceScreen: 'deals'),
              child: const Text('go'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pump();
    return (opened, clicks);
  }

  testWidgets('a foreign Amazon link opens tagged and is recorded', (
    tester,
  ) async {
    final (opened, clicks) = await tapLink(
      tester,
      'https://www.amazon.com/dp/B0CHX3QBCH',
    );
    expect(opened, <String>[
      'https://www.amazon.eg/s?k=B0CHX3QBCH&tag=zad04-21',
    ]);
    expect(clicks, <String>['deals']);
  });

  testWidgets('a SHEIN deal link does not open', (tester) async {
    final (opened, clicks) = await tapLink(
      tester,
      'https://ar.shein.com/p-1.html',
    );
    expect(opened, isEmpty);
    expect(clicks, isEmpty);
  });

  test('a tapped notification tags Amazon, records it, drops SHEIN', () async {
    final opened = <String>[];
    final clicks = <String>[];
    Future<void> tap(String url) => openSourceLink(
      url,
      amazon: (uri) async => opened.add('$uri'),
      log: (s) async => clicks.add(s),
    );
    await tap('https://www.amazon.eg/dp/B0CHX3QBCH');
    await tap('https://ar.shein.com/p-1.html');
    expect(opened, <String>[
      'https://www.amazon.eg/dp/B0CHX3QBCH?tag=zad04-21',
    ]);
    expect(clicks, <String>['push']);
  });

  testWidgets('a dashboard link goes to the SHEIN app first', (tester) async {
    const channel = MethodChannel('zad/amazon_app');
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      calls.add('${call.method} ${(call.arguments as Map)['url']}');
      return true;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );
    expect(await openInSheinApp('https://ar.shein.com/p'), isFalse);
    final launched = <Uri>[];
    await openSheinPick(
      SheinPick.fromJson(<String, Object?>{
        'id': '1',
        'title': 'x',
        'web_url': _one,
        'app_url': _one,
      })!,
      launch: (u, m) async {
        launched.add(u);
        return true;
      },
    );
    expect(calls, <String>['openShein $_one']);
    expect(launched, isEmpty);
  });
}
