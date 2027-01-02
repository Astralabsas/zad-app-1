import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/glucose/presentation/glucose_danger_screen.dart';
import 'package:zad/shared/glucose/domain/glucose.dart';

void main() {
  testWidgets('«قيس تاني» pops the danger screen with true', (tester) async {
    Object? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                result = await Navigator.push<bool>(
                  context,
                  MaterialPageRoute<bool>(
                    builder: (_) => GlucoseDangerScreen(
                      reading: GlucoseReading(
                        id: 'r',
                        value: 55,
                        unit: GlucoseUnit.mgDl,
                        at: DateTime(2026, 12, 4),
                      ),
                      danger: GlucoseDanger.low,
                      settings: const GlucoseSettings(),
                    ),
                  ),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text(zadL10nArabic.glMeasureAgain), findsOneWidget);

    await tester.tap(find.text(zadL10nArabic.glMeasureAgain));
    await tester.pumpAndSettle();
    expect(result, true);
    expect(find.byType(GlucoseDangerScreen), findsNothing);
  });
}
