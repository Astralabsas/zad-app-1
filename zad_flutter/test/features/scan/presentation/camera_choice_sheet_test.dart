import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/scan/presentation/camera_choice_sheet.dart';

void main() {
  late ZadL10n l;
  setUpAll(() async => l = await ZadL10n.delegate.load(const Locale('ar')));

  /// Opens the sheet, taps [target]; returns whether it closed, and the answer.
  Future<(bool, ZadCameraChoice?)> openAndTap(
    WidgetTester tester,
    Finder target,
  ) async {
    ZadCameraChoice? answer;
    var closed = false;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        localizationsDelegates: ZadL10n.localizationsDelegates,
        supportedLocales: ZadL10n.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async {
                  answer = await showZadCameraSheet(context);
                  closed = true;
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
    return (closed, answer);
  }

  for (final choice in ZadCameraChoice.values) {
    testWidgets('the ${choice.name} button closes the sheet with that choice', (
      tester,
    ) async {
      final (closed, answer) = await openAndTap(
        tester,
        find.byKey(ValueKey<String>('camera-${choice.name}')),
      );
      expect(closed, isTrue);
      expect(answer, choice);
    });
  }

  testWidgets('the cancel button closes the sheet with no choice', (
    tester,
  ) async {
    final (closed, answer) = await openAndTap(
      tester,
      find.text(l.camSheetCancel),
    );
    expect(closed, isTrue);
    expect(answer, isNull);
  });
}
