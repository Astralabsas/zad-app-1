// Alias table: long literal lines, one list per screen.
// ignore_for_file: lines_longer_than_80_chars
/// «زاد، الاشتراكات» / «افتح الصيدلية» / «وديني المخزن»: when the whole
/// message is only a screen name, optionally behind an opening verb, the app
/// opens the screen itself — no brain round trip. Anything longer goes to the
/// brain as before.
library;

import 'package:zad/shared/chat/domain/agent_screen.dart';

String _norm(String s) => s
    .replaceAll(RegExp('[ً-ٟـ]'), '')
    .replaceAll(RegExp('[أإآ]'), 'ا')
    .replaceAll('ة', 'ه')
    .replaceAll('ى', 'ي')
    .replaceAll(RegExp(r'[^\p{L}\p{N}\s]', unicode: true), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

// Words that may stand before the screen name; all normalized by [_norm].
const _lead = <String>{
  'زاد', 'يا', 'افتح', 'افتحلي', 'افتح لي', 'روح', 'روحلي', 'روح ل', 'روح الي',
  'وديني', 'ودني', 'خدني', 'خدني ل', 'خدني علي', 'وريني', 'ورني', 'اعرض', 'اعرضلي',
  'عايز', 'عاوز', 'عايزه', 'ابغي', 'ابي', 'بغيت', 'ممكن', 'لو سمحت', 'من فضلك', 'علي', 'الي', 'ل',
  'شاشه', 'شاشة', 'صفحه', 'قايمه', 'قائمه', 'تطبيق', 'ال', 'افتحي', 'روحي', 'وريني ال',
};

const _aliasRaw = <AgentScreen, List<String>>{
  AgentScreen.home: ['الرئيسية', 'الصفحة الرئيسية', 'البيت', 'الهوم', 'home'],
  AgentScreen.inventory: ['المخزن', 'المخزون', 'الثلاجة', 'البنتري', 'المطبخ', 'مخزن البيت'],
  AgentScreen.shopping: ['قائمة الشراء', 'قايمة الشراء', 'الشراء', 'السوق', 'قائمة التسوق', 'قايمة السوق', 'التسوق', 'طلبات البيت'],
  AgentScreen.pharmacy: ['الصيدلية', 'الصيدليه', 'الادوية', 'الدواء', 'العلاج', 'صيدلية البيت'],
  AgentScreen.budget: ['الميزانية', 'الميزانيه', 'المصاريف', 'الحركات', 'المعاملات', 'الفلوس', 'المالية'],
  AgentScreen.tasks: ['المهام', 'مهام العيلة', 'مهام البيت'],
  AgentScreen.family: ['العيلة', 'العائلة', 'الاسرة', 'الأسرة'],
  AgentScreen.familyChat: ['شات العيلة', 'شات العائلة', 'محادثة العيلة', 'دردشة العيلة'],
  AgentScreen.maintenance: ['الصيانة', 'الضمانات', 'صيانة البيت', 'صيانة العربية', 'العربية'],
  AgentScreen.subscriptions: ['الاشتراكات', 'اشتراكاتي', 'الاشتراك'],
  AgentScreen.debts: ['الديون', 'الدين', 'ديوني', 'السلف', 'الديون والسلف'],
  AgentScreen.obligations: ['الالتزامات', 'التزاماتي', 'الالتزامات الثابتة', 'الاقساط', 'الأقساط', 'الفواتير'],
  AgentScreen.insights: ['التحليلات', 'تحليلات زاد', 'الاحصائيات', 'الإحصائيات', 'رؤى زاد'],
  AgentScreen.camera: ['الكاميرا', 'كاميرا المخزون', 'صور المخزون', 'تصوير المخزون'],
  AgentScreen.cameraReceipt: ['تصوير فاتورة', 'صور فاتورة', 'مسح فاتورة', 'سكان فاتورة', 'الفاتورة'],
  AgentScreen.tasbiha: ['التسبيحة', 'المسبحة', 'التسبيح', 'السبحة'],
  AgentScreen.notifications: ['الاشعارات', 'الإشعارات', 'التنبيهات', 'اشعاراتي'],
  AgentScreen.profile: ['الملف الشخصي', 'حسابي', 'بروفايلي', 'البروفايل', 'ملفي'],
  AgentScreen.statement: ['كشف الحساب', 'كشف حساب', 'استيراد كشف حساب', 'استيراد الكشف'],
  AgentScreen.appointments: ['المواعيد', 'مواعيدي', 'الميعاد', 'التقويم', 'الاجندة', 'الأجندة'],
  AgentScreen.zadMemory: ['زاد عارف عني ايه', 'ذاكرة زاد', 'انت عارف عني ايه', 'اللي زاد عارفه'],
  AgentScreen.agentActionLog: ['سجل زاد', 'سجل تعديلات زاد', 'سجل التعديلات', 'سجل الاجراءات'],
  AgentScreen.assistantAlerts: ['اعدادات التنبيهات', 'إعدادات التنبيهات'],
  AgentScreen.recipes: ['الشيف', 'شيف زاد', 'الوصفات', 'الاكل', 'الأكل', 'وصفات'],
  AgentScreen.prices: ['الاسعار', 'الأسعار', 'اسعار الناس', 'أسعار الناس'],
  AgentScreen.goals: ['الاهداف', 'الأهداف', 'اهداف الحياة', 'أهدافي', 'اهدافي'],
  AgentScreen.nearby: ['المحلات القريبة', 'المحلات', 'القريب مني', 'محلات قريبة'],
  AgentScreen.documents: ['المستندات', 'مستنداتي', 'الاوراق', 'الأوراق', 'حارس المستندات'],
  AgentScreen.savings: ['الادخار', 'الإدخار', 'التوفير', 'المدخرات', 'الجمعية', 'الادخار العائلي'],
  AgentScreen.games: ['الالعاب', 'الألعاب', 'العاب زادو', 'ألعاب زادو', 'لعبة'],
  AgentScreen.companion: ['الرفيق', 'استوديو الرفيق', 'زادو', 'صاحبي'],
  AgentScreen.settings: ['الاعدادات', 'الإعدادات', 'اعدادات', 'السيتنجز', 'الضبط'],
  AgentScreen.achievements: ['الانجازات', 'الإنجازات', 'انجازاتي', 'الاوسمة', 'الميداليات'],
  AgentScreen.places: ['اماكني', 'أماكني', 'الاماكن', 'الأماكن'],
  AgentScreen.offers: ['العروض', 'عروضي', 'الخصومات', 'الكوبونات', 'العروض والخصومات'],
  AgentScreen.glucose: ['السكر', 'قياس السكر', 'سكري', 'قراءات السكر', 'السكري'],
  AgentScreen.prayer: ['الصلاة', 'مواقيت الصلاة', 'الصلوات', 'مواعيد الصلاة', 'الاذان', 'الأذان'],
  AgentScreen.emergency: ['الطوارئ', 'كارت الطوارئ', 'بطاقة الطوارئ', 'الاسعاف', 'الإسعاف'],
  AgentScreen.helpSupport: ['المساعدة', 'الدعم', 'الدعم الفني', 'المساعده والدعم', 'تواصل معنا'],
  AgentScreen.pharmacyRadar: ['رادار الصيدليات', 'رادار الصيدلية', 'صيدلية مناوبة', 'الصيدليات القريبة'],
};

final Map<String, AgentScreen> _alias = {
  for (final e in _aliasRaw.entries)
    for (final a in e.value) _norm(a): e.key,
};
final Set<String> _leadWords = _lead.expand((w) => _norm(w).split(' ')).toSet();

/// Number of distinct aliases the matcher knows.
int get screenAliasCount => _alias.length;

/// The screen [text] names and nothing else, or null — then it is a question
/// for the brain. «ال» is not stripped from the name itself; the table holds
/// both forms where they differ.
AgentScreen? matchScreenUtterance(String text) {
  final words = _norm(text).split(' ');
  // Drop the opening verbs/fillers from the front only; the rest must be a name.
  var i = 0;
  while (i < words.length && _leadWords.contains(words[i])) {
    i++;
  }
  if (i >= words.length) return null;
  final rest = words.sublist(i).join(' ');
  // «روح ل الصيدلية» leaves «ال…» glued to the name: try it as written, then
  // with a lone «ل» prefix removed («للصيدلية» → «الصيدلية»).
  return _alias[rest] ??
      (rest.startsWith('لل') ? _alias['ال${rest.substring(2)}'] : null);
}
