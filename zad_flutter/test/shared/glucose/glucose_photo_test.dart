// A photo read is never saved or alerted until the patient confirms it.
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/glucose/presentation/glucose_screen.dart';
import 'package:zad/shared/glucose/application/glucose_controller.dart';
import 'package:zad/shared/glucose/data/meter_scanner.dart';
import 'package:zad/shared/glucose/domain/glucose.dart';
import 'package:zad/shared/scan/data/receipt_scanner.dart';
import 'package:zad/shared/scan/domain/photo_purpose.dart';

import '../../support/quiet_household.dart';

class _Camera implements ReceiptCamera {
  @override
  Future<Uint8List?> capture(
    ReceiptImageSource source, {
    PhotoPurpose? purpose,
  }) async => Uint8List(1);
}

class _Controller extends GlucoseController {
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
  GlucoseView build() => const GlucoseView(
    data: GlucoseData(
      settings: GlucoseSettings(
        enabled: true,
        unit: GlucoseUnit.mgDl,
        low: 70,
        high: 250,
      ),
    ),
  );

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

Future<_Controller> _pump(WidgetTester tester, MeterRead? read) async {
  final controller = _Controller();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...quietOrbOverrides,
        glucoseControllerProvider.overrideWith(() => controller),
        meterCameraProvider.overrideWithValue(_Camera()),
        meterScanProvider.overrideWithValue((_) async => read),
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
  await tester.tap(find.text(zadL10nArabic.glPhoto));
  await tester.pumpAndSettle();
  return controller;
}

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

  testWidgets('unclear, or another unit: typed by hand', (tester) async {
    for (final read in <MeterRead?>[
      null,
      (value: 7, unit: GlucoseUnit.mmolL, time: null),
    ]) {
      final c = await _pump(tester, read);
      expect(find.text(zadL10nArabic.glConfirmPhotoBody), findsNothing);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        '',
      );
      expect(c.saved, isEmpty);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('«أكلت» says it was saved, or that it was not', (tester) async {
    final c = await _pump(tester, (value: 55, unit: null, time: null));
    await tester.tap(find.text(zadL10nArabic.glCancel));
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

  test('the meter camera is sharper than the receipt one', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final cam = c.read(meterCameraProvider) as ImagePickerCamera;
    expect(cam.edge, greaterThan(ImagePickerCamera.maxEdge));
    expect(cam.jpegQuality, greaterThan(ImagePickerCamera.quality));
  });
}
