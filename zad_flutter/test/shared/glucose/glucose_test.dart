import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/glucose/presentation/glucose_dialogs.dart';
import 'package:zad/shared/glucose/domain/glucose.dart';

const GlucoseSettings _mine = GlucoseSettings(
  enabled: true,
  unit: GlucoseUnit.mgDl,
  low: 70,
  high: 250,
  mealCheckMinutes: 45,
);

void main() {
  group('the danger rule is fixed and uses only the patient limits', () {
    test('no limits, no alert: there are no default thresholds', () {
      const none = GlucoseSettings(enabled: true, unit: GlucoseUnit.mgDl);
      expect(const GlucoseSettings().low, isNull);
      expect(const GlucoseSettings().high, isNull);
      expect(none.alertsReady, isFalse);
      for (final v in <double>[20, 70, 250, 900]) {
        expect(dangerOf(v, GlucoseUnit.mgDl, none), isNull);
      }
    });

    test('at or past a limit alerts; between them does not', () {
      expect(dangerOf(70, GlucoseUnit.mgDl, _mine), GlucoseDanger.low);
      expect(dangerOf(71, GlucoseUnit.mgDl, _mine), isNull);
      expect(dangerOf(249, GlucoseUnit.mgDl, _mine), isNull);
      expect(dangerOf(250, GlucoseUnit.mgDl, _mine), GlucoseDanger.high);
    });

    test('another unit is converted, never compared raw', () {
      expect(dangerOf(3, GlucoseUnit.mmolL, _mine), GlucoseDanger.low);
      expect(dangerOf(7, GlucoseUnit.mmolL, _mine), isNull);
    });
  });

  test('out of the plausible range is asked about', () {
    expect(isUnusualGlucose(39, GlucoseUnit.mgDl), isTrue);
    expect(isUnusualGlucose(120, GlucoseUnit.mgDl), isFalse);
    expect(isUnusualGlucose(120, GlucoseUnit.mmolL), isTrue);
    expect(parseHealthNumber('٧٫٥'), 7.5);
    expect(parseHealthNumber('abc'), isNull);
  });

  group('duplicate dose', () {
    final at = DateTime(2026, 12, 4, 12);
    InsulinDose dose(InsulinKind kind, Duration before) =>
        InsulinDose(id: 'd', kind: kind, units: 4, at: at.subtract(before));

    test('the same kind soon after is asked about, with the minutes', () {
      final doses = <InsulinDose>[
        dose(InsulinKind.meal, const Duration(minutes: 20)),
      ];
      expect(duplicateDoseMinutes(doses, InsulinKind.meal, at), 20);
      expect(duplicateDoseMinutes(doses, InsulinKind.long, at), isNull);
    });

    test('long-acting looks further back', () {
      final doses = <InsulinDose>[
        dose(InsulinKind.long, const Duration(hours: 5)),
      ];
      expect(duplicateDoseMinutes(doses, InsulinKind.long, at), 300);
    });
  });

  testWidgets('the units field is never filled in, even with a prescription', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: ZadL10n.localizationsDelegates,
        supportedLocales: ZadL10n.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showDoseDialog(
              context,
              data: const GlucoseData(
                regimens: <InsulinRegimen>[
                  InsulinRegimen(
                    id: 'r',
                    kind: InsulinKind.meal,
                    name: 'X',
                    units: 8,
                  ),
                ],
              ),
            ),
            child: const Text('go'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      '',
    );
  });

  group('«did you eat?»', () {
    final at = DateTime(2026, 12, 4, 13);
    InsulinDose dose(InsulinKind kind) =>
        InsulinDose(id: 'd', kind: kind, units: 4, at: at);

    test('after a meal-time dose with no meal logged', () {
      expect(
        mealCheckAt(dose(InsulinKind.meal), _mine, const <DateTime>[]),
        at.add(const Duration(minutes: 45)),
      );
    });

    test('never for long-acting', () {
      expect(
        mealCheckAt(dose(InsulinKind.long), _mine, const <DateTime>[]),
        isNull,
      );
      expect(
        pendingMealCheck(
          GlucoseData(
            settings: _mine,
            doses: <InsulinDose>[dose(InsulinKind.long)],
          ),
        ),
        isNull,
      );
    });

    test('not when a meal is logged, nor without the patient delay', () {
      expect(
        mealCheckAt(dose(InsulinKind.meal), _mine, <DateTime>[
          at.add(const Duration(minutes: 10)),
        ]),
        isNull,
      );
      expect(
        mealCheckAt(
          dose(InsulinKind.meal),
          const GlucoseSettings(enabled: true),
          const <DateTime>[],
        ),
        isNull,
      );
    });
  });

  test('the open pen has a last day', () {
    final r = InsulinRegimen(
      id: 'r',
      kind: InsulinKind.long,
      name: 'X',
      penOpened: DateTime(2026, 11, 20),
      penValidDays: 28,
    );
    expect(r.penExpiresOn, DateTime(2026, 12, 18));
  });
}
