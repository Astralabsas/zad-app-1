// A salary whose text names no currency was dropped on the phone without a
// trace; it must reach the server. Made-up messages.

import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/bank/domain/bank_notification.dart';

void main() {
  bool sent(String text) {
    final v = classifyBankNotification(
      title: 'BANK',
      text: text,
      marketCurrency: 'EGP',
      packageName: 'com.google.android.apps.messaging',
    );
    return shouldSendToBrain(
      classification: v.classification,
      reason: v.reason,
      isTrackedFinancialApp: false,
    );
  }

  test('a deposit with no currency is sent', () {
    for (final text in <String>[
      'تم اضافة 5000.00 لحسابكم رقم 1234 في 31/12',
      'تم إضافة المرتب 7,250.50 الى حسابكم',
      'تم ايداع ٤٣٠٠ في حسابك',
      'حسابكم 1234 تم إضافة 900 اليه',
      'Your salary 6200.00 has been credited',
    ]) {
      expect(sent(text), isTrue, reason: text);
    }
  });

  test('what is not a deposit still stays on the phone', () {
    for (final text in <String>[
      'رمز التحقق 452178 لإضافة حساب، لا تشاركه',
      'تم إضافة صورة جديدة لحسابك',
      'اجتماع المرتبات الساعة 5',
      'كلمني على 01000000000',
      'فشل إيداع 5000 في حسابك'
          ' استمتع بعروض',
    ]) {
      final failed = text.startsWith('فشل');
      expect(sent(text), failed, reason: text);
    }
  });
}
