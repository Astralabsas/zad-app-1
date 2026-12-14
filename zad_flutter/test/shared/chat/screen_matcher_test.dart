import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/chat/domain/agent_screen.dart';
import 'package:zad/shared/chat/domain/screen_matcher.dart';

void main() {
  test('bare names and verb + name open the screen', () {
    const cases = <String, AgentScreen>{
      'زاد، الاشتراكات': AgentScreen.subscriptions,
      'افتح الصيدلية': AgentScreen.pharmacy,
      'وديني المخزن': AgentScreen.inventory,
      'روحلي الإعدادات': AgentScreen.settings,
      'أبغى أماكني': AgentScreen.places,
      'يا زاد وريني المواعيد': AgentScreen.appointments,
      'افتح شاشة السكر': AgentScreen.glucose,
      'خدني للصيدلية': AgentScreen.pharmacy,
      'العروض': AgentScreen.offers,
      'افتح رادار الصيدليات': AgentScreen.pharmacyRadar,
    };
    cases.forEach((text, screen) {
      expect(matchScreenUtterance(text), screen, reason: text);
    });
  });

  test('anything longer or a question goes to the brain', () {
    for (final t in [
      'افتح الصيدلية وضيف بنادول',
      'الاشتراكات كام',
      'عايز اشتري لبن',
      '',
      'افتح',
    ]) {
      expect(matchScreenUtterance(t), isNull, reason: t);
    }
  });

  test('alias table is non-trivial', () {
    expect(screenAliasCount, greaterThan(100));
  });
}
