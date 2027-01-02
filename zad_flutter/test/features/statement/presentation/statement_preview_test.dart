import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/statement/domain/statement_import.dart';
import 'package:zad/features/statement/presentation/statement_preview.dart';

void main() {
  Future<List<int>> pumpRow(WidgetTester tester, PreviewRow row) async {
    final toggled = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        localizationsDelegates: ZadL10n.localizationsDelegates,
        supportedLocales: ZadL10n.supportedLocales,
        home: Scaffold(
          body: StatementRowCard(
            row: row,
            checked: false,
            onToggle: toggled.add,
          ),
        ),
      ),
    );
    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    return toggled;
  }

  testWidgets('ticking a readable row reports its row index', (tester) async {
    final toggled = await pumpRow(tester, (
      rowIndex: 3,
      date: DateTime(2026, 12),
      title: 'قهوة',
      amount: 25,
      isExpense: true,
      category: 'food',
      hasError: false,
      balanceOk: null,
    ));
    expect(toggled, <int>[3]);
  });

  testWidgets('an unreadable row cannot be ticked', (tester) async {
    final toggled = await pumpRow(tester, (
      rowIndex: 4,
      date: null,
      title: 'سطر',
      amount: null,
      isExpense: true,
      category: 'food',
      hasError: true,
      balanceOk: null,
    ));
    expect(toggled, isEmpty);
  });
}
