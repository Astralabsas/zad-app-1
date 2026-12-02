import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/bank/domain/bank_notification.dart';

void main() {
  const sms =
      'تم تنفيذ تحويل لحظي من حسابكم 4123 بمبلغ 3,500.00 جم في 19:59 يوم 11/1/26 رقم المعاملة 53a4244e للمزيد أتصل ب 16990 etisalat';

  test('BDC instant transfer reads as money with its amount', () {
    final v = classifyBankNotification(
      title: 'BDC',
      text: sms,
      marketCurrency: 'EGP',
      packageName: 'com.google.android.apps.messaging',
    );
    expect(v.classification, BankNotificationClass.ambiguous);
    expect(v.amount, 3500.0);
    expect(v.currency, 'EGP');
    expect(
      shouldSendToBrain(
        classification: v.classification,
        reason: v.reason,
        isTrackedFinancialApp: false,
      ),
      isTrue,
    );
  });

  test('InstaPay wording without a currency still reaches the server', () {
    final v = classifyBankNotification(
      title: 'InstaPay',
      text: 'تحويل لحظي بمبلغ 1200 تم بنجاح',
      marketCurrency: 'EGP',
    );
    expect(v.classification, BankNotificationClass.ambiguous);
    expect(v.amount, 1200.0);
  });
}
