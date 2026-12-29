// ZAD_PLAN ٢.٨: life-event notifications reach the server; news, chat and
// money messages keep their old path.
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/bank/data/notification_ingest.dart';
import 'package:zad/shared/bank/domain/bank_notification.dart';
import 'package:zad/shared/bank/domain/life_event_hint.dart';
import 'package:zad/shared/insights/domain/insight.dart';

const String _sms = 'com.google.android.apps.messaging';

// l10n: data-begin
const List<String> _lifeEvents = <String>[
  'تم حجز موعدكم في معمل البرج يوم الأحد 8/11 الساعة 10:30 ص',
  'أبشر: تنتهي إقامة أحد التابعين بعد 30 يوم، جددها من https://absher.sa',
  'نتيجة التحليل جاهزة، تقدر تستلمها من الفرع بعد الساعة 4',
  'شحنتك رقم 55 جاهزة للاستلام من فرع المعادي',
  'أبشر: انتهت صلاحية رخصة القيادة 12/10',
  'Your appointment at Saudi German Hospital is confirmed for 9 Nov 10:00',
];

const List<String> _notLifeEvents = <String>[
  'موعد مباراة الأهلي والزمالك الساعة 8 مساءً', // news, no «your»
  'نتيجة المباراة 2-1', // sports
  'موعدك اليوم مع الدكتور', // no date, time or link
  'رمز التحقق 4455 لموعدك', // OTP stays OTP
];
// l10n: data-end

void main() {
  test('appointments, Absher, results and parcels are life events', () {
    for (final t in _lifeEvents) {
      expect(looksLikeLifeEvent(t, packageName: _sms), isTrue, reason: t);
      final v = classifyBankNotification(title: '', text: t, packageName: _sms);
      expect(v.classification, BankNotificationClass.lifeEvent, reason: t);
      expect(
        shouldSendToBrain(
          classification: v.classification,
          reason: v.reason,
          isTrackedFinancialApp: false,
        ),
        isTrue,
        reason: t,
      );
    }
  });

  test('news, bare words, OTPs and chat apps are not', () {
    for (final t in _notLifeEvents) {
      final v = classifyBankNotification(title: '', text: t, packageName: _sms);
      expect(
        v.classification,
        isNot(BankNotificationClass.lifeEvent),
        reason: t,
      );
    }
    expect(
      looksLikeLifeEvent(_lifeEvents.first, packageName: 'com.whatsapp'),
      isFalse,
    );
  });

  test('a fine with an amount stays a money question for the server', () {
    final v = classifyBankNotification(
      title: '',
      text: 'لديك مخالفة مرورية بمبلغ 300 ريال', // l10n: data
      packageName: _sms,
    );
    expect(v.classification, BankNotificationClass.ambiguous);
  });

  test('the wire name the server reads', () {
    final payload = buildNotificationIngestPayload(
      userId: 'u',
      packageName: _sms,
      title: '',
      text: _lifeEvents.first,
      verdict: const BankNotificationVerdict(
        classification: BankNotificationClass.lifeEvent,
      ),
    );
    expect(payload['client_classification'], 'life_event');
    expect(payload['parsed'], isEmpty);
  });

  test('a life event card is told apart by its about_item', () {
    const id = '0f8fad5b-d9cb-469f-a165-70867728950e';
    expect(
      lifeEventIdOf(
        const ZadInsight(
          id: 'i',
          title: 't',
          body: 'b',
          aboutItem: 'life_event:$id',
        ),
      ),
      id,
    );
    expect(
      lifeEventIdOf(
        const ZadInsight(
          id: 'i',
          title: 't',
          body: 'b',
          aboutItem: 'لبن',
        ), // l10n: data
      ),
      isNull,
    );
  });

  group('customer-chosen apps', () {
    const chosenPkg = 'com.example.localclinic';

    test('digits, links, and Arabic/English day or time words pass as '
        'lifeEvent', () {
      // l10n: data-begin
      const positives = <String>[
        'Order #7741 is out for delivery',
        'رقم دورك ١٤ في الاستقبال',
        'Track your package at https://ship.example.test/order',
        'المعاينة اليوم مساءً في الفرع',
        'مندوب التوصيل هيوصلك بكرة',
        'تذكير بالزيارة غداً صباحاً',
        'الجلسة يوم الخميس القادم',
        'الكشف يوم الأحد في العيادة',
        'تجديد العضوية يوم السبت',
        'Doctor visit today at the main branch',
        'Your technician arrives tomorrow',
        'Delivery scheduled for Wednesday',
        'انتهت صلاحية اشتراك النادي يوم الثلاثاء',
      ];
      // l10n: data-end
      for (final text in positives) {
        final v = classifyBankNotification(
          title: '',
          text: text,
          packageName: chosenPkg,
          chosenApp: true,
        );
        expect(v.classification, BankNotificationClass.lifeEvent, reason: text);
        expect(
          shouldSendToBrain(
            classification: v.classification,
            reason: v.reason,
            isTrackedFinancialApp: false,
          ),
          isTrue,
          reason: text,
        );
      }
    });

    test('negatives never leave the phone (OTPs, chat, unchosen, news, empty, '
        'plain text, banks and SMS unchanged)', () {
      // l10n: data-begin
      final negatives = <(String label, String pkg, String text, bool chosen)>[
        ('english login code', chosenPkg, 'Your login code is 482913', true),
        ('arabic login code', chosenPkg, 'كود الدخول 918273 لحسابك', true),
        ('one-time password', chosenPkg, 'One-time password: 774411', true),
        (
          'verification code',
          chosenPkg,
          'رمز التحقق 332211 لا تشاركه مع أحد',
          true,
        ),
        ('passcode', chosenPkg, 'Your passcode for today is 665544', true),
        ('whatsapp chat', 'com.whatsapp', 'الكشف بكرة الساعة 5', true),
        (
          'telegram chat',
          'org.telegram.messenger',
          'Order #12 arrives tomorrow',
          true,
        ),
        (
          'teams ignored',
          'com.microsoft.teams',
          'Clinic visit tomorrow at 10',
          true,
        ),
        ('slack ignored', 'com.Slack', 'Standup today at 9', true),
        (
          'signal ignored',
          'org.thoughtcrime.securesms',
          'Pickup scheduled for Friday 4pm',
          true,
        ),
        (
          'gmail ignored',
          'com.google.android.gm',
          'Appointment tomorrow 10:00',
          true,
        ),
        ('app not chosen', chosenPkg, 'المندوب هيوصلك بكرة', false),
        (
          'arabic news not chosen',
          'com.example.news',
          'عاجل: انتهاء الجولة 12 اليوم بفوز مثير',
          false,
        ),
        (
          'english news not chosen',
          'com.example.news',
          'Breaking: Summit opens Thursday at 9',
          false,
        ),
        ('empty text', chosenPkg, '', true),
        ('whitespace text', chosenPkg, '   ', true),
        ('chosen greeting', chosenPkg, 'أهلاً بك في تطبيقنا', true),
        ('chosen lunch in baghdad', chosenPkg, 'أحلى غداء في بغداد', true),
        ('chosen colloquial left', chosenPkg, 'أنا سبت المفاتيح', true),
        ('chosen english plain', chosenPkg, 'The sun is bright', true),
        (
          'chosen promo non-offer',
          chosenPkg,
          'اشترك الآن في الباقة يوم الاثنين',
          true,
        ),
        ('sms casual text', _sms, 'تعالى بكرة الساعة 5', true),
      ];
      // l10n: data-end

      expect(negatives.length, greaterThanOrEqualTo(15));
      for (final (label, pkg, text, chosen) in negatives) {
        final v = classifyBankNotification(
          title: '',
          text: text,
          packageName: pkg,
          chosenApp: chosen,
        );
        expect(
          shouldSendToBrain(
            classification: v.classification,
            reason: v.reason,
            isTrackedFinancialApp: false,
          ),
          isFalse,
          reason: '$label ($pkg): ${v.classification} / ${v.reason}',
        );
      }

      // Bank messages stay unchanged even if marked chosen.
      final bankDebit = classifyBankNotification(
        title: 'AlRajhi',
        text: 'تم خصم 125.50 ريال من حسابك اليوم', // l10n: data
        packageName: 'com.alrajhibank.activity',
        marketCurrency: 'SAR',
        chosenApp: true,
      );
      expect(bankDebit.classification, BankNotificationClass.ambiguous);
      expect(bankDebit.amount, closeTo(125.50, 0.001));

      // A chosen app notification carrying an amount stays ambiguous.
      final chosenWithAmount = classifyBankNotification(
        title: '',
        text: 'فاتورة الصيانة 250 ريال يوم الخميس', // l10n: data
        packageName: chosenPkg,
        marketCurrency: 'SAR',
        chosenApp: true,
      );
      expect(chosenWithAmount.classification, BankNotificationClass.ambiguous);
      expect(chosenWithAmount.amount, closeTo(250, 0.001));
    });
  });
}
