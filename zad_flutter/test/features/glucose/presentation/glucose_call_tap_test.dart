// The call button dials the saved number; no number, no button.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';
import 'package:zad/features/glucose/presentation/glucose_call.dart';

import '../../../support/fake_url_launcher.dart';
import '../../../support/fonts.dart';
import '../../../support/tap_app.dart';

void main() {
  setUpAll(loadZadFonts);

  testWidgets('dials the number', (tester) async {
    final launcher = fakeUrlLauncher();
    await pumpTapApp(
      tester,
      const Scaffold(
        body: CallButton(label: 'كلم الدكتور', phone: ' 0100 '),
      ),
    );
    await tester.tap(find.text('كلم الدكتور'));
    await tester.pump();
    expect(launcher.launched, <(String, PreferredLaunchMode)>[
      ('tel:0100', PreferredLaunchMode.platformDefault),
    ]);
  });

  testWidgets('no number draws no button', (tester) async {
    await pumpTapApp(
      tester,
      const Scaffold(
        body: CallButton(label: 'كلم', phone: '  '),
      ),
    );
    expect(find.byType(FilledButton), findsNothing);
  });
}
