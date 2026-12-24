// A write the server refused is said, not only logged: a delete that leaves
// its row behind, or a «تمت الصيانة» that did not happen, looked like a button
// that did nothing (or worse, one that worked).

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/maintenance/presentation/maintenance_screen.dart';
import 'package:zad/features/maintenance/presentation/trusted_technicians_sheet.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';

import '../support/quiet_household.dart';

/// Reads answer [rows]; every write answers 500.
Future<SupabaseClient> _client(List<Map<String, dynamic>> rows) async {
  final client = SupabaseClient(
    'http://localhost',
    'key',
    authOptions: const AuthClientOptions(autoRefreshToken: false),
    httpClient: MockClient((request) async {
      final read = request.method == 'GET';
      return http.Response(
        jsonEncode(read ? rows : <String, dynamic>{'message': 'no'}),
        read ? 200 : 500,
        headers: <String, String>{'content-type': 'application/json'},
        request: request,
      );
    }),
  );
  String part(Object o) =>
      base64Url.encode(utf8.encode(jsonEncode(o))).replaceAll('=', '');
  final token =
      '${part(<String, String>{'alg': 'HS256'})}.'
      '${part(<String, Object>{'exp': 4102444800, 'sub': 'u1'})}.x';
  await client.auth.recoverSession(
    jsonEncode(<String, dynamic>{
      'access_token': token,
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
  setUpAll(tz_data.initializeTimeZones);

  testWidgets('a technician that was not deleted is said', (tester) async {
    final client = (await tester.runAsync(
      () => _client(<Map<String, dynamic>>[
        <String, dynamic>{
          'id': 't1',
          'name': 'Sam',
          'trade': 'plumber',
          'phone': '0100',
          'notes': null,
        },
      ]),
    ))!;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [supabaseClientProvider.overrideWithValue(client)],
        child: MaterialApp(
          theme: ZadTheme.light(),
          locale: const Locale('en'),
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          home: const Scaffold(body: TrustedTechniciansSheet()),
        ),
      ),
    );
    Future<void> settle() async {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 300));
    }

    await settle();
    // A long press removes one.
    await tester.longPress(find.text('Sam'));
    await settle();
    await settle();
    expect(find.text('Not removed — check your connection.'), findsOneWidget);
    expect(find.text('Sam'), findsOneWidget);
  });

  testWidgets('a service that was not saved is said and taken back', (
    tester,
  ) async {
    final client = (await tester.runAsync(
      () => _client(<Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'a',
          'name': 'Filter',
          'category': 'x',
          'last_service_date': '2026-01-01',
          'service_interval_days': 90,
        },
      ]),
    ))!;
    tester.view
      ..physicalSize = const Size(860, 2400)
      ..devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...quietOrbOverrides,
          accountTimeZoneProvider.overrideWithValue('Africa/Cairo'),
          supabaseClientProvider.overrideWithValue(client),
          adsAllowedProvider.overrideWithValue(false),
        ],
        child: MaterialApp(
          theme: ZadTheme.light(),
          locale: const Locale('en'),
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          home: const MaintenanceScreen(),
        ),
      ),
    );
    Future<void> settle() async {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 400));
    }

    await settle();
    final en = await ZadL10n.delegate.load(const Locale('en'));
    await tester.tap(find.byType(TextButton).first);
    await settle();
    await settle();
    expect(find.text(en.docsSaveFailedAdd), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
