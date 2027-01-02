import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/statement/presentation/statement_steps.dart';

void main() {
  late ZadL10n l;
  setUpAll(() async => l = await ZadL10n.delegate.load(const Locale('ar')));

  Future<void> pump(WidgetTester tester, Widget card) => tester.pumpWidget(
    MaterialApp(
      theme: ZadTheme.light(),
      locale: const Locale('ar'),
      localizationsDelegates: ZadL10n.localizationsDelegates,
      supportedLocales: ZadL10n.supportedLocales,
      home: Scaffold(body: SingleChildScrollView(child: card)),
    ),
  );

  testWidgets('the pick button asks the file picker to open once', (
    tester,
  ) async {
    var picks = 0;
    await pump(
      tester,
      StatementPickCard(
        error: null,
        reading: false,
        onPick: () async => picks++,
      ),
    );
    await tester.tap(find.text(l.statementPickButton));
    await tester.pump();
    expect(picks, 1);
  });

  testWidgets('the mapping switch reports the flipped sign rule', (
    tester,
  ) async {
    final inverts = <bool>[];
    await pump(tester, _mapping(onInvert: inverts.add));
    await tester.tap(find.byType(Switch));
    await tester.pump();
    expect(inverts, [true]);
  });

  testWidgets('a column picked from the dropdown is reported by its index', (
    tester,
  ) async {
    final dates = <int>[];
    await pump(
      tester,
      _mapping(
        headers: const ['H-date', 'H-title', 'H-amount'],
        onDate: dates.add,
      ),
    );
    await tester.tap(find.byType(DropdownMenu<int>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('H-amount').last);
    await tester.pumpAndSettle();
    expect(dates, [2]);
  });

  testWidgets('continue is disabled until date, title and amount are chosen', (
    tester,
  ) async {
    var confirms = 0;
    await pump(tester, _mapping(onConfirm: () => confirms++));
    await tester.tap(find.text(l.statementMapContinue));
    await tester.pump();
    expect(confirms, 0);
  });

  testWidgets('continue goes on to the review once all columns are chosen', (
    tester,
  ) async {
    var confirms = 0;
    await pump(
      tester,
      _mapping(date: 0, title: 1, amount: 2, onConfirm: () => confirms++),
    );
    await tester.tap(find.text(l.statementMapContinue));
    await tester.pump();
    expect(confirms, 1);
  });
}

Widget _mapping({
  List<String> headers = const <String>['a', 'b', 'c'],
  int? date,
  int? title,
  int? amount,
  ValueChanged<int>? onDate,
  ValueChanged<bool>? onInvert,
  VoidCallback? onConfirm,
}) => StatementMappingCard(
  headers: headers,
  date: date,
  title: title,
  amount: amount,
  category: null,
  invert: false,
  onDate: onDate ?? (_) {},
  onTitle: (_) {},
  onAmount: (_) {},
  onCategory: (_) {},
  onInvert: onInvert ?? (_) {},
  onConfirm: onConfirm ?? () {},
);
