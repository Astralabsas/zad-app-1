import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/shared/bank/presentation/bank_disclosure.dart';

void main() {
  late ZadL10n l;
  setUpAll(() async => l = await ZadL10n.delegate.load(const Locale('ar')));

  Future<List<bool>> answer(WidgetTester tester, String button) async {
    final answers = <bool>[];
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        localizationsDelegates: ZadL10n.localizationsDelegates,
        supportedLocales: ZadL10n.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async =>
                    answers.add(await discloseBankReading(context)),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(l.bankDiscloseTitle), findsOneWidget);
    await tester.tap(find.text(button));
    await tester.pumpAndSettle();
    expect(find.text(l.bankDiscloseTitle), findsNothing);
    return answers;
  }

  testWidgets('the no button closes the disclosure with false', (tester) async {
    expect(await answer(tester, l.locationDiscloseDecline), <bool>[false]);
  });

  testWidgets('the yes button closes the disclosure with true', (tester) async {
    expect(await answer(tester, l.locationDiscloseAccept), <bool>[true]);
  });
}
