// The server's `source` column wins; the wording guess stays the fallback.

import 'package:flutter_test/flutter_test.dart';
import 'package:zad/features/notifications/domain/notification_source.dart';
import 'package:zad/shared/notifications/domain/app_notification.dart';
import 'package:zad/shared/worlds/zad_world.dart';

void main() {
  test('null source falls back to the wording', () {
    expect(notificationSource('ميزانية', 'x'), ZadWorld.budget);
    expect(notificationSource('ميزانية', 'x', source: 'nope'), ZadWorld.budget);
  });

  test('a known source beats the wording', () {
    expect(notificationSource('ميزانية', 'x', source: 'subs'), ZadWorld.subs);
  });

  // Titles from agentTaskNotice (zad-brain/shared.ts) and pharmacyShortage.ts.
  // The rules above did not know these titles, so a tap could open nothing.
  for (final (title, world) in <(String, ZadWorld)>[
    ('زاد بيفكّرك بفاتورة قربت', ZadWorld.subs),
    ('زاد بيفكّرك بضمان قرب ينتهي', ZadWorld.maint),
    ('زاد بيفكّرك بالعربية', ZadWorld.maint),
    ('زاد بيتابع معاك الدوا', ZadWorld.ph),
    ('دواك في السفر', ZadWorld.ph),
    ('زاد بيتوقّع مصروف الأسبوع', ZadWorld.budget),
  ]) {
    test('«$title» opens its own page', () {
      expect(notificationSource(title, 'خد بالك من ميزانية الشهر'), world);
    });
  }

  test('the row carries source through json', () {
    final n = AppNotification.fromJson(const <String, dynamic>{
      'id': '1',
      'title': 't',
      'message': 'm',
      'created_at': '2026-12-06T00:00:00Z',
      'source': 'inv',
    });
    expect(n.source, 'inv');
    expect(n.markRead().source, 'inv');
    expect(AppNotification.fromJson(n.toJson()).source, 'inv');
  });
}
