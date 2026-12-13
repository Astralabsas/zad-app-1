import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/market/application/account_locale_writer.dart';
import 'package:zad/shared/settings/domain/account_settings.dart';

void main() {
  test('AccountSettings round-trips the chosen timezone', () {
    const s = AccountSettings(country: 'EG', timezone: 'America/New_York');
    final back = AccountSettings.fromJson(s.toJson());
    expect(back.timezone, 'America/New_York');
    expect(AccountSettings.columns, contains('timezone'));
    expect(const AccountSettings().timezone, isNull);
  });

  test('the app language names map to the server codes', () {
    expect(uiLanguageOf('arabic'), 'ar');
    expect(uiLanguageOf('english'), 'en');
    expect(uiLanguageOf('turkish'), 'tr');
    expect(uiLanguageOf('system'), isNull);
  });

}
