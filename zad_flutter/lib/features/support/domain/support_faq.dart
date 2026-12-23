/// Answers to the questions customers actually ask, for when the assistant
/// cannot be reached.
///
/// The support screen answered every question with «عذراً، لم أتمكن من
/// معالجة طلبك» whenever the model was down or out of quota — exactly when
/// people most need help. These are matched by keywords; the keyword lists
/// are matching data, in the three languages the app speaks.
library;

import 'package:zad/core/l10n/l10n.dart';

typedef _Faq = ({List<String> keys, String Function(ZadL10n l) answer});

// Matching words, never drawn.
// l10n: data-begin
final List<_Faq> _faqs = <_Faq>[
  (
    keys: <String>[
      'إشعار',
      'اشعار',
      'البنك',
      'بنك',
      'رسايل',
      'رسائل',
      'مقيد',
      'مقيّد',
      'رمادي',
      'bank',
      'notification',
      'sms',
      'restricted',
      'greyed',
      'grayed',
      'banka',
      'bildirim',
      'kısıtl',
    ],
    answer: (l) => l.faqBank,
  ),
  (
    keys: <String>[
      'مصروف',
      'رصيد الطفل',
      'ابني',
      'بنتي',
      'الأطفال',
      'اطفال',
      'عيال',
      'allowance',
      'pocket money',
      'my son',
      'my daughter',
      'kids',
      'child',
      'harçlık',
      'oğlum',
      'kızım',
      'çocuk',
    ],
    answer: (l) => l.faqAllowance,
  ),
  (
    keys: <String>[
      'فاتورة',
      'فاتوره',
      'كاميرا',
      'مسح',
      'صورة',
      'receipt',
      'invoice',
      'camera',
      'scan',
      'photo',
      'fiş',
      'fatura',
      'kamera',
      'fotoğraf',
    ],
    answer: (l) => l.faqReceipt,
  ),
  (
    keys: <String>[
      'بلد',
      'دولة',
      'عملة',
      'السوق',
      'country',
      'currency',
      'market region',
      'ülke',
      'para birimi',
    ],
    answer: (l) => l.faqCountry,
  ),
  (
    keys: <String>[
      'صوت',
      'مايك',
      'ميكروفون',
      'بيرد',
      'اتكلم',
      'كلمته',
      'voice',
      'microphone',
      'mic ',
      'speak',
      'talk',
      'mikrofon',
      'sesli',
      'konuş',
    ],
    answer: (l) => l.faqVoice,
  ),
  (
    keys: <String>[
      'ميعاد',
      'مواعيد',
      'تذكير',
      'دكتور',
      'دوا',
      'دواء',
      'جرعة',
      'appointment',
      'reminder',
      'remind',
      'doctor',
      'medicine',
      'dose',
      'randevu',
      'hatırlat',
      'doktor',
      'ilaç',
    ],
    answer: (l) => l.faqAppointments,
  ),
  (
    keys: <String>[
      'العيلة',
      'العائلة',
      'انضم',
      'كود',
      'دعوة',
      'family',
      'join',
      'invite',
      'invitation',
      'aile',
      'katıl',
      'davet',
    ],
    answer: (l) => l.faqFamily,
  ),
  (
    keys: <String>[
      'باسورد',
      'كلمة السر',
      'كلمة المرور',
      'نسيت',
      'password',
      'forgot',
      'şifre',
      'parola',
      'unuttum',
    ],
    answer: (l) => l.faqPassword,
  ),
  (
    keys: <String>[
      'حذف الحساب',
      'احذف حسابي',
      'الغي الحساب',
      'امسح حسابي',
      'delete account',
      'delete my account',
      'close my account',
      'hesabımı sil',
      'hesabı sil',
      'hesap sil',
    ],
    answer: (l) => l.faqDeleteAccount,
  ),
];
// l10n: data-end

/// The built-in answer to [question], or null when none fits. The entry
/// with the most keyword hits wins; a tie goes to the earlier entry.
String? faqAnswer(String question, [ZadL10n? l10n]) {
  // Dart lowercases the Turkish dotted capital to two characters.
  final q = question.trim().replaceAll('İ', 'i').toLowerCase();
  if (q.isEmpty) return null;
  _Faq? best;
  var bestHits = 0;
  for (final faq in _faqs) {
    final hits = faq.keys.where(q.contains).length;
    if (hits > bestHits) {
      best = faq;
      bestHits = hits;
    }
  }
  return best?.answer(l10n ?? zadL10nArabic);
}
