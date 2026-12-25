// A photo read is never saved or alerted until the patient confirms it.
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/glucose/presentation/glucose_screen.dart';
import 'package:zad/features/glucose/presentation/glucose_settings_screens.dart';
import 'package:zad/shared/glucose/application/glucose_controller.dart';
import 'package:zad/shared/glucose/data/meter_scanner.dart';
import 'package:zad/shared/glucose/domain/glucose.dart';
import 'package:zad/shared/scan/data/receipt_scanner.dart';
import 'package:zad/shared/scan/domain/photo_purpose.dart';
import 'package:zad/shared/session/product_events.dart';

import '../../support/quiet_household.dart';

class _Camera implements ReceiptCamera {
  @override
  Future<Uint8List?> capture(
    ReceiptImageSource source, {
    PhotoPurpose? purpose,
  }) async => Uint8List(1);
}

class _Controller extends GlucoseController {
  new(this.unit, {this.data});

  /// The page's data, when a test wants more than the settings.
  final GlucoseData? data;

  /// The unit in the settings; null when it was never chosen.
  GlucoseUnit? unit;

  int meals = 0;
  bool mealFails = false;

  @override
  Future<void> logMeal() async {
    if (mealFails) throw StateError('no storage');
    meals++;
  }

  final List<({double value, bool fromPhoto})> saved =
      <({double value, bool fromPhoto})>[];

  @override
  GlucoseView build() => GlucoseView(
    data: data ?? GlucoseData(
      settings: GlucoseSettings(enabled: true, unit: unit, low: 70, high: 250),
    ),
  );

  @override
  Future<void> commit(String kind, Map<String, dynamic> payload) async {
    if (kind != 'health.glucose_settings_set') return;
    unit = GlucoseUnit.of(payload['unit']);
    state = build();
  }

  @override
  Future<({GlucoseReading reading, GlucoseDanger? danger})> addReading({
    required double value,
    required DateTime at,
    String context = 'other',
    bool fromPhoto = false,
  }) async {
    saved.add((value: value, fromPhoto: fromPhoto));
    return (
      reading: GlucoseReading(
        id: 'r',
        value: value,
        unit: GlucoseUnit.mgDl,
        at: at,
      ),
      danger: null,
    );
  }
}

Future<_Controller> _pump(
  WidgetTester tester,
  MeterRead? read, {
  GlucoseUnit? unit = GlucoseUnit.mgDl,
  GlucoseData? data,
}) async {
  final controller = _Controller(unit, data: data);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...quietOrbOverrides,
        glucoseControllerProvider.overrideWith(() => controller),
        meterCameraProvider.overrideWithValue(_Camera()),
        meterScanProvider.overrideWithValue((_) async => read),
        productEventsProvider.overrideWithValue(
          ProductEvents(send: (_) async {}, signedIn: () => false),
        ),
      ],
      child: MaterialApp(
        locale: const Locale('ar'),
        localizationsDelegates: ZadL10n.localizationsDelegates,
        supportedLocales: ZadL10n.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: const GlucoseScreen(),
      ),
    ),
  );
  if (data == null) await tester.tap(find.text(zadL10nArabic.glPhoto));
  await tester.pumpAndSettle();
  return controller;
}

String _typed(WidgetTester tester) =>
    tester.widget<TextField>(find.byType(TextField)).controller!.text;

void main() {
  testWidgets('the read waits for the confirm button', (tester) async {
    final c = await _pump(tester, (value: 55, unit: null, time: '08:30'));
    expect(find.text(zadL10nArabic.glConfirmPhotoBody), findsOneWidget);
    expect(find.text('mg/dL'), findsOneWidget);
    expect(c.saved, isEmpty);

    await tester.tap(find.text(zadL10nArabic.glConfirmSave));
    await tester.pumpAndSettle();
    expect(c.saved.single, (value: 55.0, fromPhoto: true));
  });

  testWidgets('dismissed means nothing saved', (tester) async {
    final c = await _pump(tester, (value: 55, unit: null, time: null));
    await tester.tap(find.text(zadL10nArabic.glCancel));
    await tester.pumpAndSettle();
    expect(c.saved, isEmpty);
  });

  testWidgets('unclear, or the other unit refused: typed by hand', (
    tester,
  ) async {
    for (final read in <MeterRead?>[
      null,
      (value: 7, unit: GlucoseUnit.mmolL, time: null),
    ]) {
      final c = await _pump(tester, read);
      if (read != null) {
        await tester.tap(find.text(zadL10nArabic.glUnitKeep));
        await tester.pumpAndSettle();
      }
      expect(find.text(zadL10nArabic.glConfirmPhotoBody), findsNothing);
      expect(_typed(tester), '');
      expect(c.saved, isEmpty);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('the other unit accepted: the number read is kept', (
    tester,
  ) async {
    final c = await _pump(tester, (
      value: 7,
      unit: GlucoseUnit.mmolL,
      time: null,
    ));
    await tester.tap(find.byKey(const ValueKey<String>('glucose-switch-unit')));
    await tester.pumpAndSettle();
    expect(c.unit, GlucoseUnit.mmolL);
    expect(find.text(zadL10nArabic.glConfirmPhotoBody), findsOneWidget);
    expect(_typed(tester), '7');
  });

  testWidgets('a unit never chosen is asked on the spot, then the photo', (
    tester,
  ) async {
    final c = await _pump(tester, (
      value: 118,
      unit: null,
      time: null,
    ), unit: null);
    await tester.tap(
      find.byKey(ValueKey<String>('pick-${GlucoseUnit.mgDl.wire}')),
    );
    await tester.pumpAndSettle();
    expect(c.unit, GlucoseUnit.mgDl);
    expect(_typed(tester), '118');
  });

  testWidgets('«أكلت» says it was saved, or that it was not', (tester) async {
    final c = await _pump(tester, (value: 55, unit: null, time: null));
    await tester.tap(find.text(zadL10nArabic.glCancel));
    await tester.pumpAndSettle();
    // Clear of the page's docked buttons.
    await tester.drag(find.byType(ListView), const Offset(0, -200));
    await tester.pumpAndSettle();

    await tester.tap(find.text(zadL10nArabic.glAte));
    await tester.pump();
    expect(c.meals, 1);
    expect(find.text(zadL10nArabic.glAteSaved), findsOneWidget);

    c.mealFails = true;
    await tester.tap(find.text(zadL10nArabic.glAte));
    await tester.pump();
    expect(find.text(zadL10nArabic.glSaveFailed), findsOneWidget);
    expect(c.meals, 1);
  });

  testWidgets('older readings open, and the alert notice opens the settings', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(400, 6000)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _pump(
      tester,
      null,
      data: GlucoseData(
        settings: const GlucoseSettings(enabled: true, unit: GlucoseUnit.mgDl),
        readings: <GlucoseReading>[
          for (var i = 0; i < 25; i++)
            GlucoseReading(
              id: 'r$i',
              value: 100.0 + i,
              unit: GlucoseUnit.mgDl,
              at: DateTime(2026, 12, 20).subtract(Duration(hours: i)),
            ),
        ],
      ),
    );
    final trash = find.byIcon(Icons.delete_outline);
    expect(trash, findsNWidgets(20));
    await tester.tap(find.text(zadL10nArabic.glShowOlder));
    await tester.pumpAndSettle();
    expect(trash, findsNWidgets(25));
    expect(find.text(zadL10nArabic.glShowOlder), findsNothing);

    await tester.tap(find.text(zadL10nArabic.glAlertOff));
    await tester.pumpAndSettle();
    expect(find.byType(GlucoseSettingsScreen), findsOneWidget);
  });

  test('the meter camera is sharper than the receipt one', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final cam = c.read(meterCameraProvider) as ImagePickerCamera;
    expect(cam.edge, greaterThan(ImagePickerCamera.maxEdge));
    expect(cam.jpegQuality, greaterThan(ImagePickerCamera.quality));
  });
}
