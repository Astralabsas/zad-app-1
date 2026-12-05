// Item 51: hours nobody published are said to be unknown, a sighting is
// dated, consent is off until switched on, and a child sees no switch.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/pharmacy/presentation/pharmacy_radar_screen.dart';
import 'package:zad/shared/nearby/data/location_source.dart';
import 'package:zad/shared/nearby/domain/nearby.dart';
import 'package:zad/shared/pharmacy/data/pharmacy_radar_remote.dart';
import 'package:zad/shared/pharmacy/data/pharmacy_repository.dart';
import 'package:zad/shared/pharmacy/domain/medicine.dart';

class _Remote implements PharmacyRadarRemote {
  new({this.allowed = true});

  final bool allowed;
  bool on = false;
  final List<String> signals = <String>[];

  @override
  Future<RadarSharing> sharing() async => (allowed: allowed, sharing: on);

  @override
  Future<bool> setSharing({required bool on}) async => this.on = on;

  @override
  Future<RadarResult> search({
    required GeoPoint at,
    required DateTime now,
    String medicine = '',
    bool web = false,
  }) async => RadarResult.fromJson(<String, Object?>{
    'ok': true,
    'pharmacies': <Object?>[
      <String, Object?>{
        'name': 'صيدلية النور',
        'lat': 30.0,
        'lon': 31.0,
        'distance_meters': 200,
        // `open` without a source is not believed.
        'open': true,
        'signals': <Object?>[
          <String, Object?>{'kind': 'sold', 'week': '2026-11-30'},
          <String, Object?>{'kind': 'found'},
        ],
      },
    ],
  });

  @override
  Future<String> signal({
    required String kind,
    required RadarPharmacy pharmacy,
    String? medicine,
  }) async {
    signals.add(kind);
    return 'ok';
  }
}

class _Here implements LocationSource {
  @override
  Future<LocationAccess> access() async => LocationAccess.granted;

  @override
  Future<Fix?> current() async =>
      (at: const GeoPoint(30, 31), takenAt: DateTime.utc(2026, 12, 4));

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _NoMedicines implements PharmacyRepository {
  @override
  List<Medicine> cached() => const <Medicine>[];

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _pump(WidgetTester tester, _Remote remote) async {
  tester.view.physicalSize = const Size(1200, 4000);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        pharmacyRadarRemoteProvider.overrideWithValue(remote),
        locationSourceProvider.overrideWithValue(_Here()),
        pharmacyRepositoryProvider.overrideWithValue(_NoMedicines()),
      ],
      child: MaterialApp(
        theme: ZadTheme.light(),
        locale: const Locale('ar'),
        supportedLocales: ZadL10n.supportedLocales,
        localizationsDelegates: ZadL10n.localizationsDelegates,
        home: const PharmacyRadarScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(initializeDateFormatting);
  final l = zadL10nArabic;

  testWidgets('unknown hours, dated sighting, consent first', (tester) async {
    final remote = _Remote();
    await _pump(tester, remote);
    expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
    expect(find.text(l.rxTravel), findsOneWidget);

    await tester.tap(find.text(l.rxFind));
    await tester.pumpAndSettle();
    expect(find.text(l.rxUnknownHours), findsOneWidget);
    expect(find.text(l.rxOpenNow), findsNothing);
    // The undated sighting is dropped; the dated one asks to call first.
    expect(find.textContaining('اتباع هنا'), findsOneWidget);
    expect(find.textContaining('حد لقى الدوا'), findsNothing);
    expect(find.text(l.rxCallFirst), findsOneWidget);

    await tester.tap(find.text(l.rxFoundOpen));
    await tester.pumpAndSettle();
    expect(remote.signals, isEmpty, reason: 'nothing before consent');

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l.rxFoundOpen));
    await tester.pumpAndSettle();
    expect(remote.signals, <String>['open']);
  });

  testWidgets('a child account has no switch and no sharing buttons', (
    tester,
  ) async {
    await _pump(tester, _Remote(allowed: false));
    await tester.tap(find.text(l.rxFind));
    await tester.pumpAndSettle();
    expect(find.byType(Switch), findsNothing);
    expect(find.text(l.rxFoundOpen), findsNothing);
  });
}
