// The safety rule of the emulator's button walk (button_walk.dart): which
// labels it will NEVER press. Pure Dart, so test/architecture/
// button_walk_safety_test.dart can check it without a device.
//
// A label is everything a person reads on a button: its text, tooltip and
// semantics label. A button whose label holds any of these words, or that has
// no label at all, is reported SKIPPED and never pressed. The words cover
// everything that writes, buys, sends, deletes, signs out, opens the camera
// or the mic, or leaves the app. Matching is by substring on a normalised
// label (lower case, no diacritics, alef and ya variants folded), so
// «احفظ» and «حفظ» both hit.

/// Words (already normalised: see [normaliseLabel]) that make a button
/// untouchable. Arabic first, then English.
const List<String> buttonDenyWords = <String>[
  // write / save / delete
  'حفظ', 'امسح', 'مسح', 'حذف', 'شيل', 'ازال', 'الغ', 'تعديل', 'عدل',
  'اضف', 'اضاف', 'تسجيل', 'سجل', 'علم', 'تم ', 'خلصت', 'تاجيل', 'جرعه', 'اكلت',
  'تصفير', 'اعاده', 'تفعيل', 'تعطيل', 'نسخ', 'رفع', 'تحميل',
  'تصدير', 'ارفق', 'استورد', 'اختيار الكشف',
  // money / buy / subscribe
  'خصم', 'اشتر', 'شراء', 'ادفع', 'دفع', 'تاكيد', 'اكد', 'تجديد', 'جدد',
  'ترقيه', 'اعلان', 'شاهد', 'مكافا', 'كود', 'قسيمه',
  // send / share / talk
  'ارسال', 'ابعت', 'ارسل', 'مشارك', 'شارك', 'اسال', 'اتصل', 'تواصل',
  'واتساب', 'تيليجرام', 'تليجرام', 'دعو', 'ادع', 'رابط',
  // leave the app / sign out / system permission dialogs
  'خروج', 'اخرج', 'افتح', 'امازون', 'شي ان', 'متجر', 'اطلب',
  // The battery exemption & notification permission open system dialogs:
  // the driver hung on them.
  'شغال دايما', 'شغل التنبيهات', 'فعل الاشعارات',
  // camera / mic / files
  'كاميرا', 'صور', 'مايك', 'ميكروفون', 'صوت', 'تسجيل', 'مسح ضوئي', 'سكان',
  // english
  'save', 'delete', 'remove', 'clear', 'reset', 'send', 'buy', 'pay',
  'purchase', 'subscribe', 'upgrade', 'renew', 'confirm', 'sign out',
  'signout', 'log out', 'logout', 'camera', 'photo', 'scan', 'mic', 'voice',
  'record', 'share', 'amazon', 'shein', 'whatsapp', 'telegram', 'ad ',
  'watch', 'redeem', 'upload', 'download', 'export', 'import', 'copy',
  'add', 'create', 'edit', 'update', 'submit', 'apply', 'invite', 'call',
  'open ', 'order', 'checkout', 'unlock', 'claim', 'http',
  'choose statement', 'turn on notifications', 'keep zad',
];

/// Labels that only navigate back. Not unsafe, but pressing them would close
/// the very screen being walked, so they are SKIPPED too.
const List<String> buttonBackWords = <String>[
  'رجوع',
  'عوده',
  'back',
  'close',
  'اغلاق',
  'الغاء',
  'cancel',
];

/// Screens the walk only photographs, never presses: their buttons send
/// questions to the model, start games or ads, or open the purchase flow.
const Set<String> buttonLookOnlyScreens = <String>{
  'brain_hub',
  'assistant',
  'companion',
  'chef',
  'premium',
  'games',
  'achievements',
  'documents',
};

/// Lower case, no diacritics or tatweel, alef/ya/ta-marbuta folded, spaces
/// collapsed.
String normaliseLabel(String label) {
  final b = StringBuffer();
  for (final r in label.toLowerCase().runes) {
    if ((r >= 0x064B && r <= 0x065F) || r == 0x0640 || r == 0x0670) continue;
    switch (r) {
      case 0x0623 || 0x0625 || 0x0622 || 0x0671:
        b.writeCharCode(0x0627);
      case 0x0649:
        b.writeCharCode(0x064A);
      case 0x0629:
        b.writeCharCode(0x0647);
      default:
        b.writeCharCode(r);
    }
  }
  return b.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// The first deny word [label] holds, or null when it is allowed.
String? buttonDenied(String label) {
  final n = ' ${normaliseLabel(label)} ';
  for (final w in buttonDenyWords) {
    // 'ad ' and 'open ' are whole-word checks; the rest are substrings.
    if (n.contains(w.endsWith(' ') ? ' ${w.trimRight()} ' : w)) return w;
  }
  return null;
}

/// Whether [label] only goes back or closes.
bool buttonIsBack(String label) {
  final n = normaliseLabel(label);
  return buttonBackWords.any(n.contains);
}
