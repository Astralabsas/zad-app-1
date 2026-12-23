// The medicine and prescription photos: a consent screen first, a child
// never, the fixed disclaimer on both results, «مفيش سعر متاح» instead of a
// guess, an illegible line flagged, and a total only when every line has a
// price.

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/pharmacy/presentation/medicine_result_page.dart';
import 'package:zad/features/pharmacy/presentation/medicine_scan_home.dart';
import 'package:zad/features/pharmacy/presentation/prescription_result_page.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/nearby/data/location_source.dart';
import 'package:zad/shared/nearby/domain/nearby.dart';
import 'package:zad/shared/pharmacy/data/medicine_scan_remote.dart';
import 'package:zad/shared/pharmacy/data/pharmacy_radar_remote.dart';
import 'package:zad/shared/scan/data/receipt_scanner.dart';
import 'package:zad/shared/scan/domain/photo_purpose.dart';

const String _disclaimer =
    'ده تعريف بالمعلومات المكتوبة على العلبة أو الروشتة، مش توصية ولا بديل عن '
    'الدكتور أو الصيدلي. زاد مش مسؤول عن قرار علاج أو شراء. الأسعار تقريبية '
    'وممكن تختلف.';

class _Remote implements MedicineScanRemote {
  new({
    this.allowed = true,
    this.consented = false,
    this.byDrug = const <String, MedicinePrices>{},
    this.failStateOnce = false,
    this.throwOnPrices = false,
    this.onIdentify,
    this.saveCompleter,
  });

  final bool allowed;
  bool consented;
  final Map<String, MedicinePrices> byDrug;
  final List<String> searched = <String>[];
  bool failStateOnce;
  final bool throwOnPrices;
  final Future<IdentifiedMedicine?> Function()? onIdentify;
  final Completer<bool>? saveCompleter;
  bool saved = false;
  int saveCalls = 0;

  @override
  Future<MedicineScanState> state() async {
    if (failStateOnce) {
      failStateOnce = false;
      throw StateError('network');
    }
    return (allowed: allowed, consented: consented, crowdShare: false);
  }

  @override
  Future<bool> setConsent({required bool on}) async => consented = on;

  @override
  Future<IdentifiedMedicine?> identify(Uint8List image) =>
      onIdentify?.call() ?? Future<IdentifiedMedicine?>.value();

  @override
  Future<MedicinePrices> prices({
    required String name,
    String? strength,
    String? form,
  }) async {
    if (throwOnPrices) throw StateError('prices_error');
    searched.add(name);
    return byDrug[name] ?? const MedicinePrices();
  }

  @override
  Future<bool> savePrescription(List<PrescriptionLine> lines) async {
    saveCalls++;
    if (saveCompleter != null) {
      final ok = await saveCompleter!.future;
      saved = ok;
      return ok;
    }
    return saved = true;
  }

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Camera implements ReceiptCamera {
  @override
  Future<Uint8List?> capture(
    ReceiptImageSource source, {
    PhotoPurpose? purpose,
  }) async => Uint8List.fromList(<int>[1, 2, 3]);
}

class _NoRadar implements PharmacyRadarRemote {
  @override
  Future<RadarResult> search({
    required GeoPoint at,
    required DateTime now,
    String medicine = '',
    bool web = false,
  }) async => throw StateError('offline');

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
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

Future<void> _pump(WidgetTester tester, _Remote remote, Widget home) async {
  tester.view.physicalSize = const Size(1200, 4000);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        adsAllowedProvider.overrideWithValue(false),
        medicineScanRemoteProvider.overrideWithValue(remote),
        pharmacyRadarRemoteProvider.overrideWithValue(_NoRadar()),
        locationSourceProvider.overrideWithValue(_Here()),
        receiptCameraProvider.overrideWithValue(_Camera()),
      ],
      child: MaterialApp(
        theme: ZadTheme.light(),
        locale: const Locale('ar'),
        supportedLocales: ZadL10n.supportedLocales,
        localizationsDelegates: ZadL10n.localizationsDelegates,
        home: home,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

const IdentifiedMedicine _box = (
  name: 'Panadol Extra',
  strength: '500 mg',
  form: null,
  activeIngredient: null,
  indication: null,
);

void main() {
  setUpAll(initializeDateFormatting);
  final l = zadL10nArabic;

  test("the disclaimer is the owner's text in Arabic", () {
    expect(l.msDisclaimer, _disclaimer);
  });

  testWidgets('no scan before the consent screen is agreed', (tester) async {
    final remote = _Remote();
    await _pump(tester, remote, const MedicineScanHome());
    expect(find.text(l.msConsentBody), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('medicineScanBox')), findsNothing);
    expect(find.byKey(const ValueKey<String>('medicineScanRx')), findsNothing);
    expect(find.text(_disclaimer), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey<String>('medicineConsentAgree')),
    );
    await tester.pumpAndSettle();
    expect(remote.consented, isTrue);
    expect(
      find.byKey(const ValueKey<String>('medicineScanBox')),
      findsOneWidget,
    );
    expect(find.text(l.msConsentBody), findsNothing);
  });

  testWidgets('a child account gets no scan and no consent', (tester) async {
    await _pump(tester, _Remote(allowed: false), const MedicineScanHome());
    expect(find.text(l.msChildBlocked), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('medicineConsentAgree')),
      findsNothing,
    );
    expect(find.byKey(const ValueKey<String>('medicineScanBox')), findsNothing);
  });

  testWidgets('box result: no data says no price, nothing invented', (
    tester,
  ) async {
    await _pump(tester, _Remote(), const MedicineResultPage(medicine: _box));
    expect(find.text(l.msNoPrice), findsOneWidget);
    expect(find.text(_disclaimer), findsOneWidget);
    expect(find.text(l.msForUnknown), findsOneWidget, reason: 'not printed');
    expect(find.text(l.msAvailUnknown), findsOneWidget);
    expect(find.text(l.msNoPharmacies), findsOneWidget);
  });

  testWidgets('box result: labels, source, date and the printed indication', (
    tester,
  ) async {
    final remote = _Remote(
      byDrug: <String, MedicinePrices>{
        'Panadol Extra': MedicinePrices(
          crowd: (
            median: 42.5,
            low: 40,
            high: 45,
            count: 6,
            lastDate: DateTime.utc(2026, 12, 5),
            currency: 'EGP',
          ),
          web: <WebPrice>[
            (
              store: 'pharm.example.com',
              price: 85,
              currency: 'EGP',
              sourceUrl: 'https://pharm.example.com/p',
              official: false,
              fetchedAt: DateTime.utc(2026, 12, 6),
            ),
          ],
        ),
      },
    );
    await _pump(
      tester,
      remote,
      const MedicineResultPage(
        medicine: (
          name: 'Panadol Extra',
          strength: '500 mg',
          form: null,
          activeIngredient: null,
          indication: 'مسكن للألم',
        ),
      ),
    );
    expect(find.text(l.msCrowdLabel), findsOneWidget);
    expect(find.textContaining('6'), findsWidgets);
    expect(find.textContaining(l.msLabelStore), findsOneWidget);
    expect(find.textContaining('pharm.example.com'), findsOneWidget);
    expect(find.text(l.msForPrinted('مسكن للألم')), findsOneWidget);
    expect(find.text(l.msNoPrice), findsNothing);
    expect(find.text(_disclaimer), findsOneWidget);
  });

  testWidgets('prescription: illegible flagged, no total, disclaimer', (
    tester,
  ) async {
    final remote = _Remote();
    await _pump(
      tester,
      remote,
      const PrescriptionResultPage(
        lines: <PrescriptionLine>[
          (drug: 'Augmentin', strength: '1 g', quantity: '1', legible: true),
          (drug: null, strength: null, quantity: null, legible: false),
        ],
      ),
    );
    expect(find.text(l.msIllegible), findsOneWidget);
    expect(find.text(l.msRxNoTotal), findsOneWidget);
    expect(find.text(_disclaimer), findsOneWidget);
    expect(remote.searched, <String>[
      'Augmentin',
    ], reason: 'one drug per search');
  });

  testWidgets('prescription: a total only when every line has a price', (
    tester,
  ) async {
    final remote = _Remote(
      byDrug: <String, MedicinePrices>{
        'Augmentin': MedicinePrices(
          own: (price: 100, date: DateTime.utc(2026, 11)),
        ),
        'Panadol': MedicinePrices(
          own: (price: 20, date: DateTime.utc(2026, 11, 2)),
        ),
      },
    );
    await _pump(
      tester,
      remote,
      const PrescriptionResultPage(
        lines: <PrescriptionLine>[
          (drug: 'Augmentin', strength: null, quantity: '2', legible: true),
          (drug: 'Panadol', strength: null, quantity: '1', legible: true),
        ],
      ),
    );
    expect(find.text(l.msRxTotal('220')), findsOneWidget);
    expect(find.text(_disclaimer), findsOneWidget);
  });

  test('prescriptionTotal is never a partial sum', () {
    const one = <PrescriptionLine>[
      (drug: 'A', strength: null, quantity: '٣', legible: true),
    ];
    final priced = MedicinePrices(own: (price: 10, date: DateTime.utc(2026)));
    expect(prescriptionTotal(one, <MedicinePrices?>[priced]), 30);
    expect(
      prescriptionTotal(one, <MedicinePrices?>[const MedicinePrices()]),
      isNull,
    );
    expect(prescriptionTotal(one, <MedicinePrices?>[null]), isNull);
    expect(
      prescriptionTotal(
        const <PrescriptionLine>[
          (drug: 'A', strength: null, quantity: 'نص علبة', legible: true),
        ],
        <MedicinePrices?>[priced],
      ),
      isNull,
      reason: 'a quantity that is not a whole number is not guessed',
    );
  });

  testWidgets('home: unavailable lane shows fallback card, retry recovers', (
    tester,
  ) async {
    var calls = 0;
    final remote = _Remote(
      consented: true,
      onIdentify: () async {
        calls++;
        if (calls == 1) {
          throw const MedicineScanUnavailableException('جرب كمان شوية');
        }
        return _box;
      },
    );
    await _pump(tester, remote, const MedicineScanHome());
    await tester.tap(find.byKey(const ValueKey<String>('medicineScanBox')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey<String>('medicineUnavailableCard')),
      findsOneWidget,
    );
    expect(find.text('جرب كمان شوية'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('medicineManualEntry')),
      findsOneWidget,
    );

    await tester.tap(
      find.byKey(const ValueKey<String>('medicineUnavailableRetry')),
    );
    await tester.pumpAndSettle();
    expect(find.text(l.msBoxTitle), findsOneWidget);
  });

  testWidgets('home: state retry and 429 refusal message surface cleanly', (
    tester,
  ) async {
    final remote = _Remote(
      consented: true,
      failStateOnce: true,
      onIdentify: () async => throw const FunctionException(
        status: 429,
        details: <String, dynamic>{
          'error': 'free_photo_cap',
          'message': 'خلصت صور النهارده',
        },
      ),
    );
    await _pump(tester, remote, const MedicineScanHome());
    expect(
      find.byKey(const ValueKey<String>('medicineStateRetry')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey<String>('medicineStateRetry')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey<String>('medicineScanBox')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey<String>('medicineScanBox')));
    await tester.pumpAndSettle();
    expect(find.text('خلصت صور النهارده'), findsWidgets);
  });

  testWidgets('box result: price error settles cleanly and shows save btn', (
    tester,
  ) async {
    final remote = _Remote(throwOnPrices: true);
    await _pump(tester, remote, const MedicineResultPage(medicine: _box));
    expect(find.text(l.msNoPrice), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('medicineAddToPharmacy')),
      findsOneWidget,
    );
  });

  testWidgets('prescription: price error settles and save guards double tap', (
    tester,
  ) async {
    final completer = Completer<bool>();
    final remote = _Remote(throwOnPrices: true, saveCompleter: completer);
    await _pump(
      tester,
      remote,
      const PrescriptionResultPage(
        lines: <PrescriptionLine>[
          (drug: 'Augmentin', strength: '1 g', quantity: '1', legible: true),
        ],
      ),
    );
    expect(find.text(l.msNoPrice), findsOneWidget);
    await tester.tap(find.text(l.msRxSave));
    await tester.pump();
    await tester.tap(find.text(l.msRxSave));
    await tester.pump();
    expect(remote.saveCalls, 1);
    completer.complete(true);
    await tester.pumpAndSettle();
    expect(remote.saved, isTrue);
  });
}
