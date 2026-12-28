// A camera, not a gate: the real debts tab with a 500 loan, then 300 after a payment, for the promo episode.
@Tags(['screens-png'])
library;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/debts/presentation/debts_tab.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/market/application/shown_currency.dart';

import '../support/fonts.dart';
import '../support/quiet_household.dart';

Future<SupabaseClient> _client(double left) async {
  final client = SupabaseClient(
    'http://localhost',
    'key',
    authOptions: const AuthClientOptions(autoRefreshToken: false),
    httpClient: MockClient(
      (r) async => http.Response(
        jsonEncode(<Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'd1',
            'name': 'سلفة الجار',
            'remaining_balance': left,
            'interest_rate': 0,
            'minimum_payment': 100,
          },
        ]),
        200,
        headers: <String, String>{
          'content-type': 'application/json; charset=utf-8',
        },
        request: r,
      ),
    ),
  );
  String part(Object o) =>
      base64Url.encode(utf8.encode(jsonEncode(o))).replaceAll('=', '');
  await client.auth.recoverSession(
    jsonEncode(<String, dynamic>{
      'access_token':
          '${part(<String, String>{'alg': 'HS256'})}.'
          '${part(<String, Object>{'exp': 4102444800, 'sub': 'u1'})}.x',
      'refresh_token': 'r',
      'token_type': 'bearer',
      'user': <String, dynamic>{
        'id': 'u1',
        'aud': 'authenticated',
        'created_at': '2026-01-01T00:00:00Z',
        'app_metadata': <String, dynamic>{},
        'user_metadata': <String, dynamic>{},
      },
    }),
  );
  return client;
}

void main() {
  setUpAll(() async {
    tz_data.initializeTimeZones();
    await initializeDateFormatting();
    await loadZadFonts();
  });

  for (final left in <double>[500, 300]) {
    testWidgets('debts ${left.toInt()}', (tester) async {
      tester.view
        ..physicalSize = const Size(1080, 2400)
        ..devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      debugDisableShadows = false;
      final client = (await tester.runAsync(() => _client(left)))!;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ...quietHouseholdOverrides,
            adsAllowedProvider.overrideWithValue(false),
            shownCurrencyProvider.overrideWithValue('ر.س'),
            supabaseClientProvider.overrideWithValue(client),
          ],
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: ZadTheme.light(),
            locale: const Locale('ar', 'SA'),
            supportedLocales: ZadL10n.supportedLocales,
            localizationsDelegates: const [
              ZadL10n.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: const Scaffold(body: SafeArea(child: DebtsTab())),
          ),
        ),
      );
      for (var i = 0; i < 6; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 60)),
        );
        await tester.pump(const Duration(milliseconds: 300));
      }
      expect(find.textContaining('سلفة الجار'), findsWidgets);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('out/debts_${left.toInt()}.png'),
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 10));
      debugDisableShadows = true;
    });
  }
}
