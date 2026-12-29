import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/bank/domain/bank_notification.dart';
import 'package:zad/shared/bank/domain/offer_apps.dart';

void main() {
  BankNotificationVerdict read(String package, String text) =>
      classifyBankNotification(title: '', text: text, packageName: package);

  // ZAD_PLAN ١٠.١٤: a shopping app's discount went to the bin as an advert.
  test('a discount or a code from a shopping or delivery app goes to the '
      'server', () {
    for (final (package, text) in <(String, String)>[
      ('com.talabat', 'عرض خاص: خصم 30% على طلبك الجاي بكود PIZZA30'),
      ('com.hungerstation.android', 'توصيل مجاني النهارده بس'),
      ('com.amazon.mShop.android.shopping', 'Deal of the day: 40% off'),
    ]) {
      final v = read(package, text);
      expect(v.classification, BankNotificationClass.offer, reason: text);
      expect(
        shouldSendToBrain(
          classification: v.classification,
          reason: v.reason,
          isTrackedFinancialApp: false,
        ),
        isTrue,
      );
    }
  });

  test('a login code from a shopping app never leaves the phone', () {
    final v = read('com.talabat', 'رمز التحقق 4821 لا تشاركه مع أحد');
    expect(v.classification, isNot(BankNotificationClass.offer));
  });

  test(
    'an advert from a chat, an SMS app or an unknown app is not an offer',
    () {
      for (final package in <String>[
        'com.whatsapp',
        'com.google.android.apps.messaging',
        'com.example.game',
      ]) {
        expect(
          read(package, 'عرض خاص: خصم 30% على كل حاجة').classification,
          isNot(BankNotificationClass.offer),
          reason: package,
        );
      }
      expect(isOfferApp(null), isFalse);
    },
  );

  test('an order update from a delivery app is not an offer', () {
    expect(
      read(
        'com.talabat',
        'طلبك في الطريق، هيوصلك خلال 20 دقيقة',
      ).classification,
      isNot(BankNotificationClass.offer),
    );
  });

  test('a chosen app offer goes through regardless of brand', () {
    for (final (package, text) in <(String, String)>[
      ('com.example.localbakery', 'خصم 25% على المخبوزات الطازجة'),
      ('com.example.localpharmacy', 'عرض خاص: خصم يصل الى 30% بكود SAVE30'),
      ('com.example.bookstore', 'Weekend sale: 20% off with coupon READ20'),
    ]) {
      final v = classifyBankNotification(
        title: '',
        text: text,
        packageName: package,
        chosenApp: true,
      );
      expect(v.classification, BankNotificationClass.offer, reason: text);
      expect(
        shouldSendToBrain(
          classification: v.classification,
          reason: v.reason,
          isTrackedFinancialApp: false,
        ),
        isTrue,
        reason: text,
      );
      // Without customer choice, the same unknown brand is dropped.
      expect(
        read(package, text).classification,
        isNot(BankNotificationClass.offer),
        reason: 'unchosen $package',
      );
    }
  });

  test('chat, ignored, bank and SMS apps are not offers even if chosen', () {
    for (final package in <String>[
      'com.whatsapp',
      'com.whatsapp.w4b',
      'org.telegram.messenger',
      'com.microsoft.teams',
      'com.Slack',
      'org.thoughtcrime.securesms',
      'com.google.android.gm',
      'com.alrajhibank.activity',
      'com.google.android.apps.messaging',
    ]) {
      final v = classifyBankNotification(
        title: '',
        text: 'عرض خاص: خصم 30% بكود SAVE30',
        packageName: package,
        chosenApp: true,
      );
      expect(
        v.classification,
        isNot(BankNotificationClass.offer),
        reason: package,
      );
      expect(
        shouldSendToBrain(
          classification: v.classification,
          reason: v.reason,
          isTrackedFinancialApp: package == 'com.alrajhibank.activity',
        ),
        isFalse,
        reason: package,
      );
    }
  });

  test('a login code worded by the app itself never leaves the phone', () {
    for (final text in <String>[
      'كودك هو 4821',
      '4821 هو الكود الخاص بك',
      'رمزك ٤٨٢١٩٣',
      'Your code is 482193',
      'PIN: 4821',
      'كود 482913 لتسجيل الدخول واحصل على خصم 10%',
      'استخدم الكود 48 21 لتأكيد رقمك',
    ]) {
      final v = classifyBankNotification(
        title: '',
        text: text,
        packageName: 'com.example.bakery',
        chosenApp: true,
      );
      expect(
        shouldSendToBrain(
          classification: v.classification,
          reason: v.reason,
          isTrackedFinancialApp: false,
        ),
        isFalse,
        reason: text,
      );
    }
    expect(
      classifyBankNotification(
        title: '',
        text: 'خصم 20% على الكيك بكود CAKE2026 لحد الخميس',
        packageName: 'com.example.bakery',
        chosenApp: true,
      ).classification,
      BankNotificationClass.offer,
    );
  });
}
