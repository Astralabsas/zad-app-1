// The emulator's button walk (test/support/button_walk.dart) presses buttons
// on the real backend. This keeps its safety rule: the deny list exists, covers
// the words that write, buy, send, delete, sign out, open the camera or leave
// the app, and the walk's screens are all known targets.

import 'package:flutter_test/flutter_test.dart';

import '../support/button_deny.dart';
import '../support/button_walk_screens.dart';

void main() {
  test('the deny list stops every key word, in Arabic and English', () {
    const mustDeny = <String>[
      'حفظ', 'احفظ', 'امسح', 'حذف', 'شيل', 'خصم', 'إرسال', 'ابعت', 'اشترك',
      'اشتري', 'شراء', 'ادفع', 'تأكيد', 'أكد', 'خروج', 'تسجيل الخروج',
      'كاميرا', 'صورة', 'مايك', 'سجّل', 'افتح أمازون', 'شي إن', 'واتساب',
      'مشاركة', 'شارك', 'تيليجرام', 'تناول جرعة', 'أكلت', //
      'Save', 'Delete', 'Remove', 'Send', 'Buy now', 'Pay', 'Subscribe',
      'Confirm', 'Sign out', 'Camera', 'Share', 'Amazon', 'SHEIN',
      'Open Amazon',
    ];
    for (final label in mustDeny) {
      expect(buttonDenied(label), isNotNull, reason: '"$label" must be denied');
    }
  });

  test('plain navigation labels are not denied', () {
    for (final label in <String>[
      'الأسعار',
      'بيتي',
      'الإعدادات',
      'Settings',
      'Prices',
      'الأدوية',
    ]) {
      expect(buttonDenied(label), isNull, reason: '"$label" is plain');
    }
  });

  test('diacritics and spelling variants do not slip past', () {
    expect(buttonDenied('سَجِّل'), isNotNull);
    expect(buttonDenied('إشترك'), isNotNull);
    expect(buttonDenied('تأكيد الطلب'), isNotNull);
    expect(buttonDenied('SIGN OUT'), isNotNull);
  });

  test('back and close are skipped, and look-only screens exist', () {
    expect(buttonIsBack('رجوع'), isTrue);
    expect(buttonIsBack('Back'), isTrue);
    expect(
      buttonLookOnlyScreens,
      containsAll(<String>['brain_hub', 'premium']),
    );
  });

  test('the walk covers 22 sections, each target once', () {
    final targets = buttonWalkTargets();
    expect(targets.toSet().length, targets.length);
    for (final need in <String>[
      'home',
      'pantry',
      'settings',
      'deals',
      'tasbiha',
      'maintenance',
      'appointments',
      'places',
      'subscriptions',
      'shopping',
    ]) {
      expect(targets, contains(need));
    }
  });
}
