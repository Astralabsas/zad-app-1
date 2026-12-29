/// Life events in notifications (ZAD_PLAN ٢.٨): a booked appointment, a
/// government notice (Absher, an iqama or licence renewal, a traffic fine), a
/// result that is ready, a parcel waiting for pickup.
///
/// The gate in `bank_notification.dart` only lets through messages with an
/// amount (or from a named finance app), so «تم حجز موعدكم في معمل البرج يوم
/// الأحد ١٠ص» never reached the server. This is the second door: a message
/// with one of these words **and** a date, a time or a link — what a reminder
/// needs — goes to zad-brain, whose gate decides what it really is. Chat apps
/// are left out: people arranging to meet are not the household's paperwork.
///
/// ⚠️ The words are match data against incoming notification text, not UI
/// strings (CLAUDE.md i18n rule).
library;

// l10n: data-begin
// Addressed to the customer («موعدك»، «شحنتك»), never bare «موعد» or
// «نتيجة»: sports and news apps print those with a time all day, and each
// forwarded message costs a model call.
const List<String> _kLifeEventWords = <String>[
  // مواعيد
  'موعدك', 'موعدكم', 'حجز موعد', 'تم حجز', 'تأكيد الحجز', 'تأكيد موعد',
  'تذكير بموعد', 'تذكير بالموعد', 'صحتي', 'your appointment',
  'appointment is', 'appointment confirmed', 'booking confirmed',
  // حكومي
  'أبشر', 'ابشر', 'absher', 'إقامتك', 'اقامتك', 'تجديد الإقامة',
  'تجديد الاقامة', 'رخصتك', 'تجديد الرخصة', 'رخصة القيادة', 'استمارة',
  'جواز السفر', 'جوازك', 'مخالفة مرورية', 'لديك مخالفة', 'تسجيل مخالفة',
  'ناجز', 'توكلنا', 'your iqama', 'your licence', 'your license',
  'traffic violation', 'your passport',
  // نتايج
  'نتيجتك', 'نتائجكم', 'نتيجة التحليل', 'نتيجة التحاليل', 'نتائج التحاليل',
  'نتائج الفحص', 'نتيجة الفحص', 'نتيجة الأشعة', 'نتيجة الاشعة',
  'results are ready', 'result is ready',
  // شحنات
  'شحنتك', 'طردك', 'طلبك جاهز للاستلام', 'جاهزة للاستلام', 'جاهز للاستلام',
  'your parcel', 'your shipment', 'ready for pickup', 'ready for collection',
];
// l10n: data-end

/// Messaging apps between people — never forwarded on these words.
const Set<String> _kChatPackages = <String>{
  'com.whatsapp',
  'com.whatsapp.w4b',
  'org.telegram.messenger',
  'org.thunderdog.challegram',
  'com.facebook.orca',
  'com.instagram.android',
  'com.snapchat.android',
  'com.viber.voip',
  'com.imo.android.imoim',
  'jp.naver.line.android',
  'com.discord',
};

/// Packages the native listener ignores (`NotificationContent.IGNORED_PACKAGES`
/// in `zad_bank_listener`): system, stores, mail, photos, and chat apps.
const List<String> kIgnoredNotificationPackages = <String>[
  'android',
  'com.android.systemui',
  'com.android.settings',
  'com.android.providers',
  'com.android.vending',
  'com.google.android.gms',
  'com.google.android.googlequicksearchbox',
  'com.google.android.apps.nbu.files',
  'com.google.android.youtube',
  'com.google.android.gm',
  'com.google.android.apps.photos',
  'com.whatsapp',
  'com.instagram.android',
  'com.facebook',
  'com.twitter',
  'com.snapchat',
  'org.telegram',
  'org.thunderdog.challegram',
  'nekox.messenger',
  'com.discord',
  'org.thoughtcrime.securesms',
  'com.viber.voip',
  'jp.naver.line.android',
  'com.zhiliaoapp.musically',
  'com.ss.android.ugc.trill',
  'com.imo.android.imoim',
  'com.skype.raider',
  'com.microsoft.teams',
  'com.Slack',
  'com.tencent.mm',
  'com.kakao.talk',
  'com.google.android.apps.dynamite',
];

/// Whether [packageName] is a chat or ignored package that must never be sent.
bool isIgnoredNotificationPackage(String? packageName) {
  if (packageName == null || packageName.isEmpty) return false;
  if (_kChatPackages.contains(packageName)) return true;
  return kIgnoredNotificationPackages.any(
    (p) => packageName == p || packageName.startsWith('$p.'),
  );
}

final RegExp _digit = RegExp('[0-9٠-٩]'); // l10n: data
final RegExp _link = RegExp('https?://', caseSensitive: false);
final RegExp _dayOrTimeWord = RegExp(
  r'(?<!\p{L})(?:'
  'today|tonight|tomorrow|'
  'sunday|monday|tuesday|wednesday|thursday|friday|saturday|'
  // l10n: data-begin
  '(?:[وبفل])?(?:اليوم|الغد|النهارد[ةه]|الليل[ةه]|'
  'الأحد|الاحد|الإثنين|الاثنين|الثلاثاء|التلات|الأربعاء|الاربعاء|'
  'الخميس|الجمع[ةه]|السبت|الساع[ةه])|'
  '(?:و)?(?:غد(?:اً|ًا|ا)|بكر[ةه]|باكر|ثلاثاء|أربعاء|اربعاء|خميس|'
  'صباح(?:اً|ًا|ا)|مساء(?:ً|ًا)?|ظهر(?:اً|ًا)|عصر(?:اً|ًا))|'
  r'يوم\s+(?:[أاإ]حد|[إاأ]ثنين|جمع[ةه]|سبت)'
  // l10n: data-end
  r')(?!\p{L})',
  caseSensitive: false,
  unicode: true,
);

/// Whether [text] from [packageName] looks like a household life event worth
/// the server's reading.
bool looksLikeLifeEvent(String text, {String? packageName}) {
  if (isIgnoredNotificationPackage(packageName)) {
    return false;
  }
  final lower = text.toLowerCase();
  if (!_kLifeEventWords.any((w) => lower.contains(w.toLowerCase()))) {
    return false;
  }
  return _digit.hasMatch(text) || _link.hasMatch(text);
}

final RegExp _codeWithDigits = RegExp(
  // l10n: data-begin
  r'(?:كود|رمز|الرقم السري|\bcode\b|\bpin\b)[^0-9٠-٩]{0,40}[0-9٠-٩][0-9٠-٩ -]{2,}|'
  r'[0-9٠-٩][0-9٠-٩ -]{2,}[^0-9٠-٩]{0,40}(?:كود|رمز|الرقم السري|\bcode\b|\bpin\b)',
  // l10n: data-end
  caseSensitive: false,
);
final RegExp _discountWord = RegExp(
  r'خصم|تخفيض|كوبون|برومو|%|٪|\boff\b|\bcoupon\b|\bpromo\b|\bdiscount\b', // l10n: data
  caseSensitive: false,
);
final RegExp _loginWord = RegExp(
  'دخول|تسجيل|تحقق|تأكيد|تاكيد|تفعيل|حسابك|' // l10n: data
  'log ?in|sign|verif|confirm|account',
  caseSensitive: false,
);

/// Whether [text] from an app outside the fixed lists may hold a login code:
/// a code word next to digits, unless it is plainly a discount code. Those
/// apps word it their own way, so the fixed phrases of `kOtpKeywords` miss it.
bool looksLikeSecretCode(String text) =>
    _codeWithDigits.hasMatch(text) &&
    (!_discountWord.hasMatch(text) || _loginWord.hasMatch(text));

/// Whether [text] from a customer-chosen app carries a digit, a link, or a
/// day/time word worth the server's reading.
bool looksLikeChosenAppEvent(String text) =>
    _digit.hasMatch(text) ||
    _link.hasMatch(text) ||
    _dayOrTimeWord.hasMatch(text);
