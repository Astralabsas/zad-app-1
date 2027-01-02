import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/pharmacy/presentation/pharmacy_scan_row.dart';
import 'package:zad/shared/scan/data/receipt_scanner.dart';
import 'package:zad/shared/scan/domain/photo_purpose.dart';

class _Camera extends Fake implements ReceiptCamera {
  final List<(ReceiptImageSource, PhotoPurpose?)> opened = [];

  @override
  Future<Uint8List?> capture(
    ReceiptImageSource source, {
    PhotoPurpose? purpose,
  }) async {
    opened.add((source, purpose));
    return null; // the customer backed out of the camera
  }
}

void main() {
  late ZadL10n l;
  setUpAll(() async => l = await ZadL10n.delegate.load(const Locale('ar')));

  testWidgets('the scan button opens the camera for a medicine box', (
    tester,
  ) async {
    final camera = _Camera();
    final scanned = <Object>[];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          signedInUserIdProvider.overrideWithValue(() => 'user-1'),
          receiptCameraProvider.overrideWithValue(camera),
        ],
        child: MaterialApp(
          locale: const Locale('ar'),
          localizationsDelegates: ZadL10n.localizationsDelegates,
          supportedLocales: ZadL10n.supportedLocales,
          home: Scaffold(body: PharmacyScanRow(onRead: scanned.add)),
        ),
      ),
    );

    await tester.tap(find.text(l.phScanBtn));
    await tester.pumpAndSettle();

    expect(camera.opened, <(ReceiptImageSource, PhotoPurpose?)>[
      (ReceiptImageSource.camera, PhotoPurpose.medicine),
    ]);
    expect(scanned, isEmpty);
  });
}
