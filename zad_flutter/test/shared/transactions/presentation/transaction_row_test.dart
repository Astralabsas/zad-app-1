import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/transactions/domain/transaction.dart';
import 'package:zad/shared/transactions/presentation/transaction_row.dart';

void main() {
  late ZadL10n l;
  setUpAll(() async => l = await ZadL10n.delegate.load(const Locale('ar')));

  final txn = ZadTransaction.expense(
    id: 'row-1',
    userId: 'user-1',
    amount: 120,
    title: 'عيش',
    createdAt: DateTime.utc(2027, 1, 2, 9),
    wallet: Wallet.cash,
    category: 'أخرى',
  );

  Future<void> pump(WidgetTester tester) => tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        theme: ZadTheme.light(),
        locale: const Locale('ar'),
        localizationsDelegates: ZadL10n.localizationsDelegates,
        supportedLocales: ZadL10n.supportedLocales,
        home: Scaffold(body: TransactionRow(txn: txn)),
      ),
    ),
  );

  testWidgets('a tap on the row shows edit and delete, a second hides them', (
    tester,
  ) async {
    await pump(tester);
    expect(find.byTooltip(l.commonEdit), findsNothing);
    await tester.tap(find.text(txn.title));
    await tester.pump();
    expect(find.byTooltip(l.commonEdit), findsOneWidget);
    expect(find.byTooltip(l.commonDelete), findsOneWidget);
    await tester.tap(find.text(txn.title));
    await tester.pump();
    expect(find.byTooltip(l.commonEdit), findsNothing);
  });

  testWidgets('the edit button opens the edit sheet for that row', (
    tester,
  ) async {
    final edited = <ZadTransaction>[];
    ZadScreens.showEditTransactionSheet = (_, t) async => edited.add(t);
    await pump(tester);
    await tester.tap(find.text(txn.title));
    await tester.pump();
    await tester.tap(find.byTooltip(l.commonEdit));
    await tester.pump();
    expect(edited, [txn]);
    expect(find.byTooltip(l.commonEdit), findsNothing);
  });

  testWidgets('the delete button asks to delete that row', (tester) async {
    final asked = <ZadTransaction>[];
    ZadScreens.confirmDeleteTransaction = (_, _, t) async {
      asked.add(t);
      return true;
    };
    await pump(tester);
    await tester.tap(find.text(txn.title));
    await tester.pump();
    await tester.tap(find.byTooltip(l.commonDelete));
    await tester.pump();
    expect(asked, [txn]);
    expect(find.byTooltip(l.commonDelete), findsNothing);
  });
}
