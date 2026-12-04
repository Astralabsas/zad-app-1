// E22: when the bank already recorded the payment, the sheet asks one question
// before saving — whatever the receipt was said to be paid with — and never
// leaves a silent second deduction as the default. The outcomes themselves
// (link, paid in cash, something else) are driven in scan_controller_test.dart
// against a faked server; here the screen's part: the question, its default and
// its choices, and the ad slot that must not push the save button away.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/features/scan/application/scan_controller.dart';
import 'package:zad/features/scan/presentation/receipt_scan_sheet.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/ads/presentation/native_ad.dart';
import 'package:zad/shared/scan/domain/bank_twin.dart';
import 'package:zad/shared/scan/domain/scanned_receipt.dart';
import 'package:zad/shared/transactions/domain/transaction.dart';

import '../../support/fake_receipt_bank_door.dart';
import '../../support/quiet_household.dart';

class _Scan extends ScanController {
  new(this.initial);

  final ScanView initial;
  final List<BankAction> picks = <BankAction>[];

  @override
  ScanView build() => initial;

  @override
  void setBankChoice(BankAction choice) {
    picks.add(choice);
    super.setBankChoice(choice);
  }
}

ScannedReceipt _receipt({Wallet? paidWith}) => ScannedReceipt(
  total: 248.75,
  category: 'البقالة',
  storeName: 'كازيون',
  type: ReceiptType.grocery,
  paidWith: paidWith,
  items: const <ScannedReceiptItem>[
    ScannedReceiptItem(
      name: 'لبن',
      price: 30,
      quantity: 2,
      unit: 'لتر',
      category: 'ألبان',
    ),
  ],
);

/// A charge the bank recorded today.
BankCandidate today(
  String id, {
  String txnKind = 'expense',
  bool proposal = false,
  BankAction suggested = BankAction.link,
}) => bankCandidate(
  id,
  txnKind: txnKind,
  proposal: proposal,
  suggested: suggested,
  at: DateTime.now(),
);

void main() {
  late _Scan fake;

  Future<void> pump(
    WidgetTester tester, {
    BankCandidate? candidate,
    Wallet? paidWith,
    bool ads = false,
  }) async {
    fake = _Scan(
      ScanView(
        stage: ScanStage.ready,
        receipt: _receipt(paidWith: paidWith),
        bankCandidate: candidate,
      ),
    );
    tester.view.physicalSize = const Size(1080, 2400);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...quietOrbOverrides,
          scanControllerProvider.overrideWith(() => fake),
          adsAllowedProvider.overrideWithValue(ads),
        ],
        child: MaterialApp(
          theme: ZadTheme.light(),
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: SingleChildScrollView(child: ReceiptScanSheet()),
            ),
          ),
        ),
      ),
    );
  }

  bool selected(WidgetTester tester, String label) => tester
      .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, label))
      .selected;

  const same = 'المخزن بس (نفس الدفعة)';
  const cash = 'دفعتها كاش';
  const other = 'المخزن + مصروف';

  testWidgets('no bank record, no question', (tester) async {
    await pump(tester);

    expect(find.textContaining('البنك سجّل'), findsNothing);
    expect(find.text(same), findsNothing);
  });

  testWidgets('a card payment: asked, and «same payment» is the default', (
    tester,
  ) async {
    await pump(tester, candidate: today('bank-1'));

    expect(
      find.text(
        'البنك سجّل 248.75 من كازيون قبل كده. الفاتورة دي هي نفس الدفعة؟',
      ),
      findsOneWidget,
    );
    expect(find.text(same), findsOneWidget);
    expect(find.text(cash), findsOneWidget);
    expect(find.text(other), findsOneWidget);
    expect(selected(tester, same), isTrue);
    expect(selected(tester, other), isFalse);
  });

  testWidgets('a charge from an earlier day is asked about with its day, '
      'stock only chosen', (tester) async {
    final at = DateTime.now().subtract(const Duration(days: 2));
    await pump(tester, candidate: bankCandidate('bank-1', at: at));

    expect(
      find.text(
        '248.75 من كازيون يوم ${at.day}/${at.month}: '
        'الفاتورة دي هي خصم البنك ده؟',
      ),
      findsOneWidget,
    );
    expect(selected(tester, same), isTrue);
    expect(selected(tester, other), isFalse);
  });

  testWidgets('a cash receipt is asked too, and still defaults to linking', (
    tester,
  ) async {
    // The owner's case: he said he had cash; the bank had deducted already.
    await pump(
      tester,
      candidate: today('bank-1', txnKind: 'transfer'),
      paidWith: Wallet.cash,
    );

    expect(find.text(same), findsOneWidget);
    expect(selected(tester, same), isTrue);
  });

  testWidgets('the three answers reach the controller', (tester) async {
    await pump(tester, candidate: today('bank-1'));

    await tester.ensureVisible(find.text(cash));
    await tester.tap(find.text(cash));
    await tester.pump();
    expect(selected(tester, cash), isTrue);
    expect(
      find.text('حركة البنك دي هتتحسب سحب كاش، والفاتورة هتتخصم من الكاش.'),
      findsOneWidget,
    );

    await tester.tap(find.text(other));
    await tester.pump();
    expect(selected(tester, other), isTrue);
    expect(find.textContaining('هتتحسب سحب كاش'), findsNothing);

    await tester.tap(find.text(same));
    await tester.pump();
    expect(selected(tester, same), isTrue);

    expect(fake.picks, <BankAction>[
      BankAction.treatAsWithdrawal,
      BankAction.separate,
      BankAction.link,
    ]);
  });

  testWidgets('a withdrawal the server suggests starts on «paid in cash»', (
    tester,
  ) async {
    await pump(
      tester,
      candidate: today(
        'atm-1',
        txnKind: 'transfer',
        suggested: BankAction.treatAsWithdrawal,
      ),
    );

    expect(selected(tester, cash), isTrue);
  });

  testWidgets('a pending notification cannot be «paid in cash»', (
    tester,
  ) async {
    await pump(tester, candidate: today('p-1', proposal: true));

    expect(find.text(same), findsOneWidget);
    expect(find.text(cash), findsNothing);
    expect(find.text(other), findsOneWidget);
  });

  testWidgets('the ad slot is there, empty until an ad loads, and the save '
      'button stays on screen', (tester) async {
    await pump(tester, ads: true);

    expect(find.byType(ZadNativeAd), findsOneWidget);
    // Nothing loaded in a test: no room taken, the button right under it.
    expect(tester.getSize(find.byType(ZadNativeAd)).height, 0);
    expect(find.text('احفظ وضيف للمخزن'), findsOneWidget);
    await tester.ensureVisible(find.text('احفظ وضيف للمخزن'));
    final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
    expect(
      tester.getRect(find.text('احفظ وضيف للمخزن')).bottom,
      lessThanOrEqualTo(screen.height),
    );
  });

  testWidgets('ads off (kids mode, subscribers): the slot takes no room', (
    tester,
  ) async {
    await pump(tester);

    expect(tester.getSize(find.byType(ZadNativeAd)).height, 0);
  });
}
