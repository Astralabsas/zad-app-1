import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/budget/presentation/coverage_note.dart';
import 'package:zad/shared/budget/domain/spend_coverage.dart';

void main() {
  late ZadL10n l;
  setUpAll(() async => l = await ZadL10n.delegate.load(const Locale('ar')));

  Future<int> tapNote(
    WidgetTester tester,
    SpendCoverage coverage,
    String title,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        localizationsDelegates: ZadL10n.localizationsDelegates,
        supportedLocales: ZadL10n.supportedLocales,
        home: Scaffold(
          body: CoverageNote(coverage: coverage, onTap: () => taps++),
        ),
      ),
    );
    expect(find.text(title), findsOneWidget);
    await tester.tap(find.text(title));
    await tester.pump();
    return taps;
  }

  testWidgets('tapping the blind note opens what lets Zad see more', (
    tester,
  ) async {
    final taps = await tapNote(
      tester,
      const SpendCoverage(low: 0, high: 0),
      l.coverageBlind,
    );
    expect(taps, 1);
  });

  testWidgets('tapping the partial note opens what lets Zad see more', (
    tester,
  ) async {
    final taps = await tapNote(
      tester,
      const SpendCoverage(low: 30, high: 50),
      l.coveragePartial('30–50%'),
    );
    expect(taps, 1);
  });
}
