// A receipt whose lines do not add up to its total is asked about.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/scan/presentation/receipt_mismatch.dart';
import 'package:zad/shared/scan/domain/receipt_check.dart';
import 'package:zad/shared/scan/domain/scanned_receipt.dart';

ScannedReceipt _receipt(
  double total,
  List<(double, double)> lines, {
  ReceiptType type = ReceiptType.grocery,
}) => ScannedReceipt(
  total: total,
  category: '',
  storeName: 'x',
  type: type,
  items: <ScannedReceiptItem>[
    for (final (price, quantity) in lines)
      ScannedReceiptItem(
        name: 'a',
        price: price,
        quantity: quantity,
        unit: 'u',
        category: 'c',
      ),
  ],
);

void main() {
  test('adding up either way, or by rounding, is a match', () {
    expect(
      receiptLinesMismatch(_receipt(30, <(double, double)>[(10, 1), (20, 2)])),
      isNull,
    );
    expect(
      receiptLinesMismatch(_receipt(50, <(double, double)>[(10, 1), (20, 2)])),
      isNull,
    );
    expect(
      receiptLinesMismatch(_receipt(100, <(double, double)>[(99.6, 1)])),
      isNull,
    );
  });

  test('a difference is reported; no lines or no purchase is not', () {
    expect(
      receiptLinesMismatch(_receipt(45, <(double, double)>[(10, 1), (20, 1)])),
      30,
    );
    expect(receiptLinesMismatch(_receipt(45, <(double, double)>[])), isNull);
    expect(
      receiptLinesMismatch(
        _receipt(45, <(double, double)>[(1, 1)], type: ReceiptType.budgetCard),
      ),
      isNull,
    );
  });

  testWidgets('both figures are offered; a second time, no retake', (
    tester,
  ) async {
    double? picked;
    Widget card(VoidCallback? onRetake) => MaterialApp(
      locale: const Locale('en'),
      supportedLocales: ZadL10n.supportedLocales,
      localizationsDelegates: ZadL10n.localizationsDelegates,
      home: Scaffold(
        body: ReceiptMismatchCard(
          printed: 45,
          sum: 30,
          chosen: 45,
          money: (v) => v.toStringAsFixed(0),
          onChoose: (v) => picked = v,
          onRetake: onRetake,
        ),
      ),
    );

    await tester.pumpWidget(card(() {}));
    expect(find.text('Take it again'), findsOneWidget);
    await tester.tap(find.text('Items 30'));
    expect(picked, 30);

    await tester.pumpWidget(card(null));
    expect(find.text('Take it again'), findsNothing);
  });
}
