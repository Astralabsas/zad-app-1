// «عروضي» deals: a deal card opens its page and tells the brain, a code card
// opens its source, the Amazon button opens a tagged search and is counted,
// and the copy button copies the code and says so.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/components/zad_card.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/nearby/data/popular_stores_repository.dart';
import 'package:zad/features/nearby/domain/popular_stores.dart';
import 'package:zad/features/nearby/presentation/deals_view.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/affiliate/data/affiliate_repository.dart';
import 'package:zad/shared/affiliate/domain/affiliate.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';

import '../../../support/fonts.dart';
import '../../../support/tap_app.dart';

const String _dealUrl = 'https://example.com/flyer';
const String _codeUrl = 'https://example.com/post';
const String _item = 'لبن كامل الدسم عبوة كبيرة';

const Map<String, Object?> _deals = <String, Object?>{
  'country': 'SA',
  'deals': <Object?>[
    <String, Object?>{
      'store': 'بنده',
      'item_name': _item,
      'price': 12.5,
      'price_before': 18,
      'currency': 'ريال',
      'saving': 31,
      'source_kind': 'flyer',
      'source_url': _dealUrl,
    },
  ],
  'codes': <Object?>[
    <String, Object?>{
      'store': 'noon',
      'code': 'ZAD10',
      'discount_percent': 10,
      'source_kind': 'post',
      'source_url': _codeUrl,
    },
  ],
};

// What zad-brain was asked, in order (the deal signal and the paid lookup).
final List<Map<String, dynamic>> _brain = <Map<String, dynamic>>[];

String _session() {
  String part(Object o) =>
      base64Url.encode(utf8.encode(jsonEncode(o))).replaceAll('=', '');
  final jwt =
      '${part(<String, Object>{'alg': 'HS256'})}.'
      '${part(<String, Object>{'sub': 'u1', 'exp': 4102444800})}.c2ln';
  return jsonEncode(<String, Object?>{
    'access_token': jwt,
    'token_type': 'bearer',
    'refresh_token': 'r',
    'expires_in': 3600,
    'user': <String, Object?>{
      'id': 'u1',
      'aud': 'authenticated',
      'app_metadata': <String, Object?>{},
      'user_metadata': <String, Object?>{},
      'created_at': '2026-01-01T00:00:00Z',
    },
  });
}

// Built outside the tests: its auth client starts a timer the fake clock
// would otherwise count as pending. Answers every call from made-up data.
final SupabaseClient _client = SupabaseClient(
  'https://example.supabase.co',
  'anon',
  authOptions: const AuthClientOptions(autoRefreshToken: false),
  httpClient: MockClient((request) async {
    final isBrain = request.url.path.endsWith('/functions/v1/zad-brain');
    if (isBrain) _brain.add(jsonDecode(request.body) as Map<String, dynamic>);
    final body = request.url.path.endsWith('/zad_my_deals')
        ? _deals
        : isBrain
        ? <String, Object?>{}
        : <Object>[];
    return http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      200,
      request: request,
      headers: <String, String>{
        'content-type': 'application/json; charset=utf-8',
      },
    );
  }),
);

/// Lets the client's I/O finish; the fake clock does not run it.
Future<void> _wait(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Pumps the page with the deals and records every link and click.
Future<void> _openPage(
  WidgetTester tester, {
  required List<String> opened,
  required List<String> clicks,
}) async {
  await pumpTapApp(
    tester,
    Scaffold(
      body: SingleChildScrollView(
        child: DealsView(
          builder: (context, deals) => Column(children: deals.cards),
        ),
      ),
    ),
    overrides: [
      supabaseClientProvider.overrideWithValue(_client),
      accountCountryProvider.overrideWithValue('SA'),
      accountTimeZoneProvider.overrideWithValue('Asia/Riyadh'),
      adsAllowedProvider.overrideWithValue(false),
      affiliateProductsProvider.overrideWith(
        (ref) async => const <AffiliateProduct>[],
      ),
      popularStoresProvider('SA')
          .overrideWith((ref) async => const <PopularStore>[]),
      amazonOpenerProvider.overrideWithValue((u) async => opened.add('$u')),
      amazonClickLoggerProvider.overrideWithValue((s) async => clicks.add(s)),
    ],
  );
  await _wait(tester);
}

void main() {
  setUpAll(() async {
    await loadZadFonts();
    await initializeDateFormatting('ar');
    await _client.auth.recoverSession(_session());
  });
  final l = lookupZadL10n(const Locale('ar'));

  setUp(_brain.clear);

  testWidgets('a deal card opens its page and tells the brain', (tester) async {
    final opened = <String>[];
    final clicks = <String>[];
    await _openPage(tester, opened: opened, clicks: clicks);
    await tester.ensureVisible(find.text(_item));
    await tester.tap(find.text(_item));
    await tester.pump();
    await _wait(tester);
    expect(opened, <String>[_dealUrl]);
    expect(clicks, isEmpty);
    expect(
      _brain.where((b) => b['action'] == 'deal_signal'),
      <Map<String, dynamic>>[
        {'action': 'deal_signal', 'item': _item, 'store': 'بنده'},
      ],
    );
  });

  testWidgets('the Amazon button opens a tagged search and is counted', (
    tester,
  ) async {
    final opened = <String>[];
    final clicks = <String>[];
    await _openPage(tester, opened: opened, clicks: clicks);
    final amazon = find.text(l.dealsOnAmazon);
    await tester.ensureVisible(amazon);
    await tester.tap(amazon);
    await tester.pump();
    expect(opened, <String>[amazonSuggestUrl(_item, 'SA')]);
    expect(clicks, <String>['deals']);
  });

  testWidgets('a code card opens its source page', (tester) async {
    final opened = <String>[];
    final clicks = <String>[];
    await _openPage(tester, opened: opened, clicks: clicks);
    final codeCard = find.ancestor(
      of: find.widgetWithText(OutlinedButton, 'ZAD10'),
      matching: find.byType(ZadCard),
    );
    // The title, not the copy button, which copies instead.
    final title = find.descendant(of: codeCard, matching: find.byType(Text));
    await tester.ensureVisible(title.first);
    await tester.tap(title.first);
    await tester.pump();
    expect(opened, <String>[_codeUrl]);
    expect(clicks, isEmpty);
  });

  testWidgets('the copy button copies the code and says so', (tester) async {
    final opened = <String>[];
    final clicks = <String>[];
    final copied = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied.add((call.arguments as Map)['text'] as String);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await _openPage(tester, opened: opened, clicks: clicks);
    final copy = find.widgetWithText(OutlinedButton, 'ZAD10');
    await tester.ensureVisible(copy);
    await tester.tap(copy);
    await tester.pump();
    expect(copied, <String>['ZAD10']);
    expect(find.text(l.dealsCopied('ZAD10')), findsOneWidget);
    expect(opened, isEmpty);
    expect(clicks, isEmpty);
  });
}
