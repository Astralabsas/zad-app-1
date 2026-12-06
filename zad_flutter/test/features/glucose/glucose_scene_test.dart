// The sugar page's Zado with his meter: the screen shows the real latest
// reading, a tap on the meter or on Zado answers with one line by the
// patient's own limits, a long press adds a reading, and under reduced motion
// it holds still (the line still shows).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/glucose/presentation/glucose_scene.dart';
import 'package:zad/shared/glucose/domain/glucose.dart';

import '../../support/quiet_household.dart';

const _settings = GlucoseSettings(
  enabled: true,
  unit: GlucoseUnit.mgDl,
  low: 70,
  high: 250,
);

GlucoseReading _reading(double v) => GlucoseReading(
  id: 'r',
  value: v,
  unit: GlucoseUnit.mgDl,
  at: DateTime(2026, 12),
);

void main() {
  final l = zadL10nArabic;
  final lineFinder = find.byKey(const ValueKey<String>('glucose-line'));

  Future<void> pump(
    WidgetTester tester, {
    GlucoseReading? latest,
    GlucoseSettings settings = _settings,
    bool still = false,
    double width = 400,
    double textScale = 1,
    VoidCallback? onAdd,
    VoidCallback? onOpenAlert,
  }) async {
    tester.view
      ..physicalSize = Size(width, 900)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: quietOrbOverrides,
        child: MaterialApp(
          theme: ZadTheme.light(),
          locale: const Locale('ar'),
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              disableAnimations: still,
              textScaler: TextScaler.linear(textScale),
            ),
            child: child!,
          ),
          home: Scaffold(
            body: ListView(
              children: <Widget>[
                GlucoseScene(
                  latest: latest,
                  settings: settings,
                  onAdd: onAdd,
                  onOpenAlert: onOpenAlert,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }

  Future<void> drain(WidgetTester tester) =>
      tester.pump(const Duration(seconds: 8));

  test('the band follows the existing limits and invents none', () {
    expect(glucoseBandOf(null, _settings), GlucoseBand.none);
    expect(glucoseBandOf(_reading(120), _settings), GlucoseBand.inRange);
    expect(glucoseBandOf(_reading(70), _settings), GlucoseBand.low);
    expect(glucoseBandOf(_reading(250), _settings), GlucoseBand.high);
    expect(
      glucoseBandOf(
        _reading(300),
        const GlucoseSettings(unit: GlucoseUnit.mgDl),
      ),
      GlucoseBand.unset,
    );
  });

  testWidgets('renders with and without a reading', (tester) async {
    await pump(tester, latest: _reading(120));
    expect(
      find.bySemanticsLabel(
        '${l.glSceneMeterLabel}. ${l.glSceneLabelReading('120 mg/dL')}',
      ),
      findsOneWidget,
    );
    expect(lineFinder, findsNothing);
    await tester.pumpWidget(const SizedBox());
    await pump(tester);
    expect(
      find.bySemanticsLabel('${l.glSceneMeterLabel}. ${l.glSceneLabelNone}'),
      findsOneWidget,
    );
  });

  testWidgets('a tap on the meter says the real number, never a made-up one', (
    tester,
  ) async {
    await pump(tester, latest: _reading(137.5));
    await tester.tap(find.bySemanticsLabel(RegExp(l.glSceneMeterLabel)));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(l.glSceneMeasured('137.5 mg/dL')), findsOneWidget);
    await drain(tester);
    expect(lineFinder, findsNothing);

    await tester.pumpWidget(const SizedBox());
    await pump(tester);
    await tester.tap(find.bySemanticsLabel(RegExp(l.glSceneMeterLabel)));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(l.glSceneNone), findsOneWidget);
    await drain(tester);
  });

  testWidgets('a tap on Zado answers by the band', (tester) async {
    final cases = <(double, String)>[
      (120, l.glSceneInRange),
      (60, l.glPastLow),
      (300, l.glPastHigh),
    ];
    for (final (value, line) in cases) {
      await pump(tester, latest: _reading(value), onOpenAlert: () {});
      await tester.tap(find.bySemanticsLabel(RegExp(l.glSceneZadoLabel)));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text(line), findsOneWidget);
      expect(
        find.text(l.glSceneOpenAlert),
        value == 120 ? findsNothing : findsOneWidget,
      );
      await drain(tester);
      await tester.pumpWidget(const SizedBox());
    }
    await pump(
      tester,
      latest: _reading(120),
      settings: const GlucoseSettings(),
    );
    await tester.tap(find.bySemanticsLabel(RegExp(l.glSceneZadoLabel)));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(l.glSceneNoLimits), findsOneWidget);
    await drain(tester);
  });

  testWidgets('the alert button opens the alert', (tester) async {
    var opened = 0;
    await pump(tester, latest: _reading(300), onOpenAlert: () => opened++);
    await tester.tap(find.bySemanticsLabel(RegExp(l.glSceneZadoLabel)));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text(l.glSceneOpenAlert));
    expect(opened, 1);
    await drain(tester);
  });

  testWidgets('a long press on Zado adds a reading', (tester) async {
    var added = 0;
    await pump(tester, latest: _reading(120), onAdd: () => added++);
    await tester.longPress(find.bySemanticsLabel(RegExp(l.glSceneZadoLabel)));
    await tester.pump(const Duration(milliseconds: 300));
    expect(added, 1);
  });

  testWidgets('reduced motion holds still and the tap still shows the line', (
    tester,
  ) async {
    await pump(tester, latest: _reading(120), still: true);
    expect(tester.binding.hasScheduledFrame, isFalse);
    await tester.tap(find.bySemanticsLabel(RegExp(l.glSceneMeterLabel)));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(l.glSceneMeasured('120 mg/dL')), findsOneWidget);
    await drain(tester);
  });

  testWidgets('no overflow at 320 wide and 1.3x text, targets >= 44', (
    tester,
  ) async {
    await pump(
      tester,
      latest: _reading(300),
      width: 320,
      textScale: 1.3,
      onOpenAlert: () {},
    );
    await tester.tap(find.bySemanticsLabel(RegExp(l.glSceneZadoLabel)));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    expect(
      tester
          .getSize(find.bySemanticsLabel(RegExp(l.glSceneMeterLabel)))
          .shortestSide,
      greaterThanOrEqualTo(44),
    );
    await drain(tester);
  });
}
