// The picker's side: nothing is saved until the customer says which market,
// and what they tap is what reaches the gate.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/market/presentation/market_selection_screen.dart';
import 'package:zad/shared/market/application/market_gate_controller.dart';
import 'package:zad/shared/market/domain/market.dart';

import '../../support/quiet_household.dart';

/// Records the choice instead of saving it, so the test never reaches Hive.
class _RecordingGate extends MarketGateController {
  final List<Market> chosen = <Market>[];

  @override
  MarketGate build() => MarketGate.missing;

  @override
  Future<void> choose(Market market) async => chosen.add(market);
}

void main() {
  late _RecordingGate gate;

  Future<void> pumpScreen(WidgetTester tester, {double scale = 1}) async {
    gate = _RecordingGate();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...quietOrbOverrides,
          marketGateProvider.overrideWith(() => gate),
        ],
        child: MaterialApp(
          theme: ZadTheme.light(),
          locale: const Locale('ar'),
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: MarketSelectionScreen(),
          ),
        ),
      ),
    );
  }

  ElevatedButton confirmButton(WidgetTester tester) =>
      tester.widget<ElevatedButton>(find.byType(ElevatedButton));

  testWidgets('the button does nothing until a market is picked', (
    tester,
  ) async {
    await pumpScreen(tester);
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.text('وين موطنك؟'), findsOneWidget);
    expect(confirmButton(tester).onPressed, isNull);
  });

  testWidgets('what is tapped is what is chosen', (tester) async {
    await pumpScreen(tester);
    await tester.pump(const Duration(milliseconds: 600));

    expect(
      find.byKey(const ValueKey<String>('market-scene-picking')),
      findsOneWidget,
    );
    await tester.tap(find.text('مصر'));
    await tester.pump();
    expect(confirmButton(tester).onPressed, isNotNull);
    expect(
      find.byKey(const ValueKey<String>('market-scene-picked')),
      findsOneWidget,
    );

    await tester.tap(find.byType(ElevatedButton));
    await tester.pump();

    expect(gate.chosen, <Market>[marketFor('EG')!]);
  });

  testWidgets('searching narrows the grid', (tester) async {
    await pumpScreen(tester);
    await tester.pump(const Duration(milliseconds: 600));

    await tester.enterText(find.byType(TextField), 'TRY');
    await tester.pump();
    expect(find.text('تركيا'), findsOneWidget);
    expect(find.text('مصر'), findsNothing);
  });

  testWidgets('the continue button stays pinned while the page scrolls, at '
      'the largest text scale', (tester) async {
    tester.view
      ..physicalSize = const Size(360, 640)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpScreen(tester, scale: 2);
    await tester.pump(const Duration(milliseconds: 600));

    final before = tester.getRect(find.byType(ElevatedButton));
    expect(before.bottom, lessThanOrEqualTo(640));
    expect(before.top, greaterThanOrEqualTo(0));

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -400));
    await tester.pump();

    expect(tester.getRect(find.byType(ElevatedButton)), before);
    expect(tester.takeException(), isNull);
    expect(
      Directionality.of(tester.element(find.text('وين موطنك؟'))),
      TextDirection.rtl,
    );
  });
}
