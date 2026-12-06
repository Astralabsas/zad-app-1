import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/env/zad_env.dart';

void main() {
  // A release build whose ADMOB_* CI secret is unset gets an empty define; the
  // ad widgets treat an empty unit as "no ads", so the env must never be empty.
  test('every AdMob unit has a production id without any define', () {
    for (final unit in <String>[
      ZadEnv.admobInterstitialUnit,
      ZadEnv.admobInlineUnit,
      ZadEnv.admobNativeUnit,
      ZadEnv.admobAppOpenUnit,
    ]) {
      expect(unit, startsWith('ca-app-pub-4433736715872551/'));
    }
  });
}
