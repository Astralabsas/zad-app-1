import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/shared/market/domain/market.dart';
import 'package:zad/shared/market/presentation/market_picker_grid.dart';

void main() {
  late ZadL10n l;
  setUpAll(() async => l = await ZadL10n.delegate.load(const Locale('ar')));

  testWidgets('tapping a country tile picks that market', (tester) async {
    final picked = <Market>[];
    final first = kMarkets.first;
    await tester.pumpWidget(
      MaterialApp(
        theme: ZadTheme.light(),
        locale: const Locale('ar'),
        localizationsDelegates: ZadL10n.localizationsDelegates,
        supportedLocales: ZadL10n.supportedLocales,
        home: Scaffold(
          body: MarketPickerGrid(selected: null, onSelect: picked.add),
        ),
      ),
    );
    await tester.tap(find.text(l.marketName(first.country)));
    await tester.pump();
    expect(picked, [first]);
  });
}
