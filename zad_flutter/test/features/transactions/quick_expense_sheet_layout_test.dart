// The quick expense sheet on a 360x640 phone with the keyboard up (QA
// 2026-12-07): the send button stays on screen, the keyboard does not open on
// its own, and Back with the keyboard up closes the keyboard, not the sheet.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/transactions/presentation/quick_expense_sheet.dart';

Future<void> _open(WidgetTester tester, {required double keyboard}) async {
  tester.view.physicalSize = const Size(360, 640);
  tester.view.devicePixelRatio = 1;
  tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        theme: ZadTheme.light(),
        locale: const Locale('ar'),
        localizationsDelegates: ZadL10n.localizationsDelegates,
        supportedLocales: ZadL10n.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showQuickExpenseSheet(context),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  testWidgets('send stays above a 300dp keyboard at 640dp', (tester) async {
    await _open(tester, keyboard: 300);
    final send = tester.getRect(find.byType(FilledButton));
    expect(send.bottom, lessThanOrEqualTo(640 - 300));
    expect(send.top, greaterThanOrEqualTo(0));
  });

  testWidgets('the sheet does not raise the keyboard by itself', (
    tester,
  ) async {
    await _open(tester, keyboard: 0);
    final fields = tester.widgetList<TextField>(find.byType(TextField));
    expect(fields.any((f) => f.autofocus), isFalse);
  });

  testWidgets('Back with the keyboard up keeps the sheet and its input', (
    tester,
  ) async {
    await _open(tester, keyboard: 300);
    await tester.enterText(find.byType(TextField).first, 'قهوة');
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(QuickExpenseSheet), findsOneWidget);
    expect(find.text('قهوة'), findsOneWidget);
  });

  testWidgets('Back with no keyboard closes the sheet', (tester) async {
    await _open(tester, keyboard: 0);
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(QuickExpenseSheet), findsNothing);
  });
}
