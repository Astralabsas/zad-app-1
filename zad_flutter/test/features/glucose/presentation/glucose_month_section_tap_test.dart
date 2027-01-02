// The month's share button builds the PDF, writes it to the temporary folder,
// and hands the system that one file, titled as the report.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/glucose/presentation/glucose_month_section.dart';
import 'package:zad/shared/glucose/application/glucose_report_pdf.dart';
import 'package:zad/shared/glucose/domain/glucose.dart';

import '../../../support/fonts.dart';
import '../../../support/tap_app.dart';

/// Real time for the PDF to be built and written.
Future<void> _waitFor(WidgetTester tester, bool Function() done) async {
  await tester.runAsync(() async {
    for (var i = 0; i < 500 && !done(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
  });
  await tester.pump();
}

void main() {
  setUpAll(loadZadFonts);

  testWidgets('share hands over the report PDF with its title', (tester) async {
    final l = lookupZadL10n(const Locale('ar'));
    final tmp = Directory.systemTemp.createTempSync('zad_glucose_month_test');
    addTearDown(() => tmp.deleteSync(recursive: true));

    final shared = <Map<Object?, Object?>>[];
    const share = MethodChannel('dev.fluttercommunity.plus/share');
    const paths = MethodChannel('plugins.flutter.io/path_provider');
    tester.binding.defaultBinaryMessenger
      ..setMockMethodCallHandler(share, (call) async {
        shared.add(call.arguments as Map<Object?, Object?>);
        return null;
      })
      ..setMockMethodCallHandler(
        paths,
        (call) async =>
            call.method == 'getTemporaryDirectory' ? tmp.path : null,
      );
    addTearDown(() {
      tester.binding.defaultBinaryMessenger
        ..setMockMethodCallHandler(share, null)
        ..setMockMethodCallHandler(paths, null);
    });

    await pumpTapApp(
      tester,
      const Scaffold(
        body: SingleChildScrollView(
          child: GlucoseMonthSection(
            data: GlucoseData(
              settings: GlucoseSettings(enabled: true, unit: GlucoseUnit.mgDl),
            ),
          ),
        ),
      ),
    );
    final button = find.widgetWithText(OutlinedButton, l.glReportShare);
    expect(button, findsOneWidget);

    // The PDF is written on the real event loop, so the tap runs there.
    await tester.runAsync(() => tester.tap(button));
    await _waitFor(tester, () => shared.isNotEmpty);

    expect(shared, hasLength(1));
    final params = shared.single;
    expect(params['subject'], l.glReportTitle);
    final files = params['paths']! as List<Object?>;
    expect(files, hasLength(1));
    final path = files.single! as String;
    expect(path, endsWith(glucoseReportFileName(DateTime.now())));
    expect(params['mimeTypes'], <String>['application/pdf']);
    expect(File(path).readAsBytesSync().sublist(0, 4), '%PDF'.codeUnits);
  });
}
