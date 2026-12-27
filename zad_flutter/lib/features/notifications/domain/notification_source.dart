/// Which world a notification came from, so it can wear that world's colour
/// and drawing. Old rows store no source, so it is read from the words the
/// alert was written with (the smart alerts and the server's reminders).
library;

import 'package:zad/shared/worlds/zad_world.dart';

/// The world a notification belongs to; [ZadWorld.notif] when none fits.
///
/// [source] is the row's `app_notifications.source` (a [ZadWorld] name); when
/// it is null or unknown the wording below is read instead.
ZadWorld notificationSource(String title, String message, {String? source}) {
  final named = ZadWorld.values.asNameMap()[source];
  if (named != null) return named;
  final text = '$title $message';
  // l10n: data-begin
  // Matched against the alert's own wording (smart_notifications.dart and the
  // server's reminders) — never shown.
  // The server's reminder titles name their subject; the message may mention
  // another one, so the title is read first.
  if (title.contains('فاتورة')) return ZadWorld.subs;
  if (title.contains('ضمان') || title.contains('بيفكّرك بالعربية')) {
    return ZadWorld.maint;
  }
  if (title.contains('معاك الدوا') || title.contains('دواك')) {
    return ZadWorld.ph;
  }
  if (title.contains('مصروف الأسبوع')) return ZadWorld.budget;
  if (text.contains('ميزانية')) return ZadWorld.budget;
  if (text.contains('تجديد') || text.contains('اشتراك')) return ZadWorld.subs;
  if (text.contains('دواء') ||
      text.contains('جرعة') ||
      text.contains('صيدلية')) {
    return ZadWorld.ph;
  }
  if (text.contains('مخزون') || text.contains('خلص') || text.contains('طعام')) {
    return ZadWorld.inv;
  }
  if (text.contains('موعد')) return ZadWorld.appt;
  if (text.contains('صيانة')) return ZadWorld.maint;
  if (text.contains('مستند') || text.contains('وثيقة')) return ZadWorld.docs;
  // l10n: data-end
  return ZadWorld.notif;
}
