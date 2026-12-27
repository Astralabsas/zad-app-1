// «أماكني وعروضي»: every door opens the one page on its own section, a code
// two lists carry shows once, and the three sections fit 360x640 at text x1.3.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:zad/app/places_offers_screen.dart';
import 'package:zad/app/wiring/screens_wiring.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/nearby/application/nearby_controller.dart';
import 'package:zad/features/nearby/presentation/nearby_view.dart';
import 'package:zad/features/offers/application/offers_controller.dart';
import 'package:zad/features/offers/domain/offers.dart';
import 'package:zad/features/offers/presentation/offers_screen.dart';
import 'package:zad/features/places/application/street_alerts_controller.dart';
import 'package:zad/features/places/presentation/my_places_screen.dart';
import 'package:zad/features/places/presentation/street_alerts_section.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/affiliate/data/affiliate_repository.dart';
import 'package:zad/shared/affiliate/domain/affiliate.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/nearby/data/location_source.dart';
import 'package:zad/shared/worlds/world_scene.dart';
import 'package:zad/shared/worlds/zad_world.dart';

import '../support/fonts.dart';
import '../support/quiet_household.dart';

class _Alerts extends StreetAlertsController {
  @override
  StreetAlertsView build() =>
      const StreetAlertsView(status: StreetAlertsStatus.off);
}

class _Nearby extends NearbyController {
  @override
  NearbyView build() => const NearbyView(access: LocationAccess.denied);

  @override
  Future<void> recheck() async {}
}

class _Offers extends OffersController {
  @override
  OffersState build() => const OffersState(
    partner: <Offer>[
      Offer(
        id: 'p',
        source: OfferSource.partner,
        store: 'Noon',
        title: 'خصم على أول طلب',
        code: 'ZAD50',
      ),
    ],
    loading: false,
  );

  @override
  Future<void> refresh() async {}
}

const Map<String, Object?> _deals = <String, Object?>{
  'country': 'SA',
  'deals': <Object?>[
    <String, Object?>{
      'store': 'بنده',
      'item_name': 'لبن كامل الدسم عبوة كبيرة',
      'price': 12.5,
      'price_before': 18,
      'currency': 'ريال',
      'saving': 31,
      'source_kind': 'flyer',
      'source_url': 'https://example.com/flyer',
    },
  ],
  'codes': <Object?>[
    <String, Object?>{
      'store': 'noon',
      'code': 'zad50',
      'discount_percent': 10,
      'source_kind': 'post',
      'source_url': 'https://example.com/a',
    },
    <String, Object?>{
      'store': 'جاهز',
      'code': 'JAHEZ20',
      'discount_percent': 20,
      'source_kind': 'post',
      'source_url': 'https://example.com/b',
    },
  ],
};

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
// would otherwise count as pending.
final SupabaseClient _client = SupabaseClient(
  'https://example.supabase.co',
  'anon',
  authOptions: const AuthClientOptions(autoRefreshToken: false),
  httpClient: MockClient(
    (request) async => http.Response.bytes(
      utf8.encode(
        jsonEncode(
          request.url.path.endsWith('/zad_my_deals') ? _deals : <Object>[],
        ),
      ),
      200,
      request: request,
      headers: <String, String>{
        'content-type': 'application/json; charset=utf-8',
      },
    ),
  ),
);

List<Override> get _overrides => <Override>[
  ...quietOrbOverrides,
  supabaseClientProvider.overrideWithValue(_client),
  accountTimeZoneProvider.overrideWithValue('Africa/Cairo'),
  accountCountryProvider.overrideWithValue('SA'),
  affiliateProductsProvider.overrideWith(
    (ref) async => const <AffiliateProduct>[],
  ),
  streetAlertsControllerProvider.overrideWith(_Alerts.new),
  nearbyControllerProvider.overrideWith(_Nearby.new),
  offersControllerProvider.overrideWith(_Offers.new),
  adsAllowedProvider.overrideWithValue(false),
];

Widget _app(Widget home) => ProviderScope(
  overrides: _overrides,
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ZadTheme.light(),
    locale: const Locale('ar'),
    supportedLocales: ZadL10n.supportedLocales,
    localizationsDelegates: ZadL10n.localizationsDelegates,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        disableAnimations: true,
        textScaler: const TextScaler.linear(1.3),
      ),
      child: child!,
    ),
    home: home,
  ),
);

void _phone(WidgetTester tester, {double height = 640, double dpr = 1}) {
  tester.view
    ..physicalSize = Size(360 * dpr, height * dpr)
    ..devicePixelRatio = dpr;
  addTearDown(tester.view.reset);
}

// The client awaits real I/O-shaped futures.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpAll(() async {
    await loadZadFonts();
    tz_data.initializeTimeZones();
    await initializeDateFormatting('ar');
    await _client.auth.recoverSession(_session());
  });

  final doors = <String, (OpenScreen Function(), Type)>{
    'أماكني': (() => ZadScreens.showMyPlaces, MyPlacesSection),
    'the places world': (
      () => ZadScreens.worldScreen(ZadWorld.places)!,
      MyPlacesSection,
    ),
    'عروضي': (() => ZadScreens.showOffersScreen, OffersSection),
    'the offers world': (
      () => ZadScreens.worldScreen(ZadWorld.offers)!,
      OffersSection,
    ),
    'the shops nearby': (() => ZadScreens.showNearbyStores, NearbyList),
  };

  for (final MapEntry(key: name, value: (door, section)) in doors.entries) {
    testWidgets('$name opens the one page on its section', (tester) async {
      wireScreens();
      _phone(tester);
      late BuildContext at;
      await tester.pumpWidget(
        _app(
          Builder(
            builder: (c) {
              at = c;
              return const Scaffold();
            },
          ),
        ),
      );
      // The route's future completes only when it is popped.
      door()(at).ignore();
      await tester.pump();
      await _settle(tester);
      expect(find.byType(PlacesOffersScreen), findsOneWidget);
      expect(find.byType(section), findsOneWidget);
      expect(find.text('أماكني وعروضي'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('the three tabs hold each thing once at 360x640, x1.3', (
    tester,
  ) async {
    _phone(tester);
    await tester.pumpWidget(_app(const PlacesOffersScreen()));
    await _settle(tester);
    expect(find.byType(StreetAlertsSection), findsOneWidget);
    expect(find.byTooltip('تذكير بمكان'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('عروضي').last);
    await _settle(tester);
    final page = find.descendant(
      of: find.byType(OffersSection),
      matching: find.byType(Scrollable),
    );
    Future<void> reach(Finder f) async {
      await tester.scrollUntilVisible(f, 150, scrollable: page.first);
      await tester.pump();
    }

    // The coupon and the same code from the deals: once.
    await reach(find.text('ZAD50'));
    expect(find.text('ZAD50'), findsOneWidget);
    await reach(find.text('JAHEZ20'));
    expect(find.text('zad50'), findsNothing);
    await reach(find.text('لبن كامل الدسم عبوة كبيرة'));
    await reach(find.textContaining('عمولة'));
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('المحلات القريبة'));
    await _settle(tester);
    expect(find.text('حدّد مكاني'), findsOneWidget);
    expect(find.text('نشوف إيه حواليك؟'), findsOneWidget);
    expect(find.textContaining('مفيش حاجة قريبة'), findsNothing);
    expect(find.byType(WorldSceneCanvas), findsNothing);
    final bar = tester.widget<TabBar>(find.byType(TabBar));
    final indicator = bar.indicator! as UnderlineTabIndicator;
    expect(indicator.borderSide.width, 3);
    expect(bar.dividerHeight, 0);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  for (final s in PlacesOffersSection.values) {
    testWidgets('screenshot: ${s.name}', (tester) async {
      _phone(tester, height: 800, dpr: 2);
      await tester.pumpWidget(_app(PlacesOffersScreen(section: s)));
      await _settle(tester);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('../../build/screens/places_offers_${s.name}.png'),
      );
      await tester.pumpWidget(const SizedBox());
    }, skip: Platform.environment['ZAD_SCREENS'] != '1');
  }
}
