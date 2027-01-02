// «ده المرتب؟» on home: shown only for an open question; the answer is sent.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/home/data/salary_ask_remote.dart';
import 'package:zad/features/home/presentation/salary_ask_card.dart';
import 'package:zad/shared/market/application/shown_currency.dart';

void main() {
  test('an answered or broken row is no question', () {
    const facts = <String, dynamic>{'amount': 9000, 'day': 31};
    expect(parseSalaryAsk(<String, dynamic>{'id': 'm', 'facts': facts}), (
      id: 'm',
      amount: 9000.0,
      day: 31,
    ));
    expect(
      parseSalaryAsk(<String, dynamic>{
        'id': 'm',
        'facts': <String, dynamic>{...facts, 'answer': 'no'},
      }),
      isNull,
    );
    expect(parseSalaryAsk(<String, dynamic>{'id': 'm'}), isNull);
  });

  testWidgets('asks once and sends «لأ»; a failed answer keeps the card', (
    tester,
  ) async {
    SalaryAsk? open = (id: 'm', amount: 9000, day: 31);
    var ok = false;
    final sent = <String>[];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          shownCurrencyProvider.overrideWithValue('ج.م'),
          salaryAskProvider.overrideWith((ref) async => open),
          salaryAnswerProvider.overrideWithValue((id, {required yes}) async {
            sent.add('$id:$yes');
            if (ok) open = null;
            return ok;
          }),
        ],
        child: const MaterialApp(
          locale: Locale('ar'),
          localizationsDelegates: ZadL10n.localizationsDelegates,
          supportedLocales: ZadL10n.supportedLocales,
          home: Scaffold(body: SalaryAskCard()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('نزلّك 9,000 ج.م. ده المرتب؟'), findsOneWidget);
    expect(find.text('لو أيوه، الشهر يبدأ من يوم 31.'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('salary-no')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('salary-ask')), findsOneWidget);

    ok = true;
    await tester.tap(find.byKey(const ValueKey<String>('salary-no')));
    await tester.pumpAndSettle();
    expect(sent, <String>['m:false', 'm:false']);
    expect(find.byKey(const ValueKey<String>('salary-ask')), findsNothing);
  });
}
