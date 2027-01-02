// The live market strip's taps: the retry row asks for prices again (and is
// inert while a fetch runs), and «ضيف سعر» calls its callback.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/prices/application/live_market_controller.dart';
import 'package:zad/features/prices/presentation/live_market_ticker.dart';

const _price = MarketPriceItem(symbol: 'طماطم 1kg', price: 21);

Future<void> _show(
  WidgetTester tester, {
  required List<MarketPriceItem> prices,
  required LiveFetchState state,
  required VoidCallback onRetry,
  VoidCallback? onContributePrice,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: ZadTheme.light(),
      locale: const Locale('ar'),
      localizationsDelegates: ZadL10n.localizationsDelegates,
      supportedLocales: ZadL10n.supportedLocales,
      home: Scaffold(
        body: LiveMarketTicker(
          prices: prices,
          fetchState: state,
          onRetry: onRetry,
          onContributePrice: onContributePrice,
        ),
      ),
    ),
  );
  // The marquee repeats forever; one frame is enough for a tap.
  await tester.pump();
}

void main() {
  final l = lookupZadL10n(const Locale('ar'));

  testWidgets('the empty strip asks for prices again when tapped', (
    tester,
  ) async {
    var retries = 0;
    await _show(
      tester,
      prices: const <MarketPriceItem>[],
      state: LiveFetchState.fetched,
      onRetry: () => retries++,
    );
    await tester.tap(find.text(l.tickerEmpty));
    await tester.pump();
    expect(retries, 1);
  });

  testWidgets('the refresh pill asks again, but not while a fetch runs', (
    tester,
  ) async {
    var retries = 0;
    await _show(
      tester,
      prices: const <MarketPriceItem>[_price],
      state: LiveFetchState.fetched,
      onRetry: () => retries++,
    );
    await tester.tap(find.byIcon(Icons.refresh));
    await tester.pump();
    expect(retries, 1);

    await _show(
      tester,
      prices: const <MarketPriceItem>[_price],
      state: LiveFetchState.loading,
      onRetry: () => retries++,
    );
    await tester.tap(find.byIcon(Icons.refresh));
    await tester.pump();
    expect(retries, 1);
  });

  testWidgets('«ضيف سعر» calls the contribute callback', (tester) async {
    var contributed = 0;
    await _show(
      tester,
      prices: const <MarketPriceItem>[_price],
      state: LiveFetchState.fetched,
      onRetry: () {},
      onContributePrice: () => contributed++,
    );
    await tester.tap(find.text(l.tickerContribute).first);
    await tester.pump();
    expect(contributed, 1);
  });
}
