// A Saudi account's screens (country SA, currency SAR, ar_SA): the currency is
// written in Arabic on every screen, days take their plural form, digits are
// one kind, and the Egyptian wording seen on those screens has a Saudi one.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:zad/core/l10n/app_language.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart' show lookupZadL10n;
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/budget/application/budget_controller.dart';
import 'package:zad/shared/budget/application/display_currency.dart';
import 'package:zad/shared/budget/domain/budget_snapshot.dart';
import 'package:zad/shared/transactions/domain/transaction.dart';
import 'package:zad/shared/transactions/presentation/transaction_row.dart';

class _Budget extends BudgetController {
  @override
  BudgetView build() => BudgetView(
    snapshot: BudgetSnapshot.fromJson(const <String, dynamic>{
      'user_id': 'u',
      'currency': 'SAR',
      'timezone': 'Asia/Riyadh',
    }),
  );

  @override
  Future<void> refresh({bool force = false}) async {}
}

ZadTransaction _row(String id, {String? currency}) =>
    ZadTransaction.fromJson(<String, dynamic>{
      'id': id,
      'user_id': 'u',
      'amount': 342,
      'title': id,
      'currency': currency,
      'created_at': '2026-12-07T09:00:00Z',
      'wallet': 'card',
      'txn_kind': 'expense',
      'is_expense': true,
    });

void main() {
  setUpAll(() => initializeDateFormatting('ar'));

  ProviderContainer container(String language) {
    final c = ProviderContainer(
      overrides: [
        budgetControllerProvider.overrideWith(_Budget.new),
        appLocaleProvider.overrideWithValue(Locale(language)),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  test('Arabic reads «ر.س», other languages keep the code', () {
    expect(container('ar').read(displayCurrencyProvider), 'ر.س');
    expect(container('en').read(displayCurrencyProvider), 'SAR');
    expect(container('tr').read(displayCurrencyProvider), 'SAR');
  });

  testWidgets('a transaction row names its currency, its own when it has one', (
    tester,
  ) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container('ar'),
        child: MaterialApp(
          locale: kSaudiArabic,
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          home: Scaffold(
            body: Column(
              children: <Widget>[
                TransactionRow(txn: _row('own')),
                TransactionRow(txn: _row('foreign', currency: 'EGP')),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('ر.س'), findsOneWidget);
    expect(find.text('ج.م'), findsOneWidget);
    expect(find.text('SAR'), findsNothing);
  });

  test('days take the Arabic plural', () {
    final l = lookupZadL10n(kSaudiArabic);
    expect(l.pantryDaysLeft(1), 'باقي يوم');
    expect(l.pantryDaysLeft(2), 'باقي يومين');
    expect(l.pantryDaysLeft(5), 'باقي 5 أيام');
    expect(l.pantryDaysLeft(21), 'باقي 21 يوم');
    expect(l.oblInDays(8), 'بعد 8 أيام');
    expect(l.oblInDays(21), 'بعد 21 يوم');
  });

  test('spent of a limit is a sentence, not a slash', () {
    expect(
      lookupZadL10n(kSaudiArabic).moneyOfLimit('410', '1,000 ر.س'),
      '410 من 1,000 ر.س',
    );
  });

  test('dates are written in the same digits as amounts', () {
    final day = DateTime(2026, 12, 7, 17);
    expect(DateFormat('EEEE d MMM', 'ar').format(day), contains('7'));
    expect(DateFormat.jm('ar').format(day), contains('5:00'));
    expect(DateFormat.d('ar').format(day), '7');
  });

  test('the Egyptian lines on the main screens have a Saudi wording', () {
    final eg = lookupZadL10n(const Locale('ar'));
    final sa = lookupZadL10n(kSaudiArabic);
    for (final (String a, String b) in <(String, String)>[
      (eg.pantryLegendLow(2), sa.pantryLegendLow(2)),
      (eg.pantryLegendExpiring(2), sa.pantryLegendExpiring(2)),
      (eg.amazonChipsNote, sa.amazonChipsNote),
      (eg.familyTitleOf('فهد'), sa.familyTitleOf('فهد')),
      (eg.worldLabelFamily, sa.worldLabelFamily),
      (eg.apptVoiceTitle, sa.apptVoiceTitle),
      (eg.apptVoiceBody, sa.apptVoiceBody),
      (eg.apptPlacesLink, sa.apptPlacesLink),
      (eg.placesOutingsTitle, sa.placesOutingsTitle),
      (eg.placesStillLearning, sa.placesStillLearning),
    ]) {
      expect(b, isNot(a));
    }
  });
}
