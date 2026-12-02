import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/home/presentation/purchase_rating_row.dart';

Widget _host(String item, PurchaseRatingWriter writer) => ProviderScope(
  overrides: [purchaseRatingWriterProvider.overrideWithValue(writer)],
  child: MaterialApp(
    locale: const Locale('ar'),
    localizationsDelegates: ZadL10n.localizationsDelegates,
    supportedLocales: ZadL10n.supportedLocales,
    home: Scaffold(body: PurchaseRatingRow(itemName: item)),
  ),
);

void main() {
  for (final r in ['necessary', 'impulse', 'disliked']) {
    testWidgets('tap $r writes it', (t) async {
      final calls = <(String, String)>[];
      await t.pumpWidget(_host('لبن', (n, x) async => calls.add((n, x))));
      expect(find.byKey(const ValueKey('purchase_rating_row')), findsOneWidget);
      await t.tap(find.byKey(ValueKey('purchase_rating_$r')));
      await t.pump();
      expect(calls, [('لبن', r)]);
      expect(find.byType(ActionChip), findsNothing);
    });
  }

  testWidgets('no row without an item name', (t) async {
    await t.pumpWidget(_host('  ', (n, x) async {}));
    expect(find.byType(ActionChip), findsNothing);
  });

  testWidgets('dismiss removes the row without writing', (t) async {
    var n = 0;
    await t.pumpWidget(_host('لبن', (a, b) async => n++));
    await t.tap(find.byKey(const ValueKey('purchase_rating_dismiss')));
    await t.pump();
    expect(find.byType(ActionChip), findsNothing);
    expect(n, 0);
  });

  testWidgets('failure shows snackbar and keeps the row', (t) async {
    await t.pumpWidget(_host('لبن', (a, b) async => throw Exception('x')));
    await t.tap(find.byKey(const ValueKey('purchase_rating_impulse')));
    await t.pump();
    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.byType(ActionChip), findsNWidgets(3));
  });
}
