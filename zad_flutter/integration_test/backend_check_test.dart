// Walks the main screens on a real emulator against the REAL backend, signed in
// with a QA account (test/support/backend_walk.dart, test/support/
// backend_routes.dart). Phase one is READ ONLY: it opens pages and takes
// pictures. Phase two, the button walk (test/support/button_walk.dart), then
// presses the buttons a customer would on every screen and reports the dead
// or broken ones as «ZADBUTTON|status|screen|label|note» lines. It never
// presses anything that can write, buy, send, delete, sign out, open the
// camera or mic or leave the app (test/support/button_deny.dart); it only
// photographs and closes the sheets a press opens. It reports, it never gates.
//
// Needs four values, passed as --dart-define by
// .github/scripts/backend_check.sh from the GitHub Secrets ZAD_QA_URL,
// ZAD_QA_KEY, ZAD_QA_EMAIL, ZAD_QA_PW. When any is empty the test prints
// «ZADBACKEND|SKIPPED|no ZAD_QA secrets» and passes.
// Nothing here prints a value of them.
//
// Pictures: each «ZADSHOT|name» line makes the script take an `adb screencap`.
// Summary: «ZADBACKEND|PASS|name» and «ZADBACKEND|FAIL|name|reason» lines.
// Cloud only (.github/workflows/emulator-visual-check.yml).

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:integration_test/integration_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:zad/app/wiring/zad_wiring.dart';
import 'package:zad/app/zad_shell.dart';
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/data/providers.dart';

import '../test/support/backend_walk.dart';
import '../test/support/button_walk_screens.dart';
import '../test/support/screen_tour.dart' show tourApp;

const String _url = String.fromEnvironment('ZAD_QA_URL');
const String _key = String.fromEnvironment('ZAD_QA_KEY');
const String _email = String.fromEnvironment('ZAD_QA_EMAIL');
const String _pw = String.fromEnvironment('ZAD_QA_PW');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final configured =
      _url.isNotEmpty && _key.isNotEmpty && _email.isNotEmpty && _pw.isNotEmpty;

  Future<void> shot(String name) async {
    debugPrintSynchronously('ZADSHOT|$name');
    // The host needs the frame to stay while it captures (~100ms in logcat).
    await Future<void>.delayed(const Duration(milliseconds: 1500));
  }

  testWidgets('backend: every main screen, then its buttons', (tester) async {
    if (!configured) {
      debugPrintSynchronously('ZADBACKEND|SKIPPED|no ZAD_QA secrets');
      return;
    }
    wireZad();
    tz_data.initializeTimeZones();
    await initializeDateFormatting('ar');
    await initializeDateFormatting('en');
    await Hive.initFlutter();
    final store = await ZadLocalStore.open();
    await Supabase.initialize(url: _url, publishableKey: _key);
    // Late async errors (ad load, network) land here, not in the binding's
    // handler, which would fail the test; restored in tearDown.
    final previous = FlutterError.onError;
    FlutterError.onError = (d) => debugPrintSynchronously(
      'ZADBACKEND|APPERR|${d.exceptionAsString().split('\n').first}',
    );
    addTearDown(() => FlutterError.onError = previous);
    try {
      await Supabase.instance.client.auth.signInWithPassword(
        email: _email,
        password: _pw,
      );
    } on Object catch (e) {
      // The type only: a message could quote the request.
      debugPrintSynchronously('ZADBACKEND|FAIL|sign_in|${e.runtimeType}');
      fail('QA sign-in failed (${e.runtimeType})');
    }

    final container = ProviderContainer(
      overrides: [localStoreProvider.overrideWithValue(store)],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(tourApp(container, const ZadShell()));

    final walk = BackendWalk(tester, shot);
    await walk.run();
    for (final r in walk.results) {
      debugPrintSynchronously(
        r.passed
            ? 'ZADBACKEND|PASS|${r.name}'
            : 'ZADBACKEND|FAIL|${r.name}|${r.reason.replaceAll('|', '/')}',
      );
    }

    // Phase two: the buttons. Same session, same account. Never gates.
    try {
      await shellButtonWalk(
        tester,
        shot,
        debugPrintSynchronously,
      ).run(buttonWalkScreens(tester));
    } on Object catch (e) {
      debugPrintSynchronously(
        'ZADBUTTON|ERROR|button_walk|-|walk threw ${e.runtimeType}',
      );
    }

    final failed = walk.results.where((r) => !r.passed).toList();
    expect(failed, isEmpty, reason: failed.map((r) => r.name).join(', '));
  }, timeout: const Timeout(Duration(minutes: 26)));
}
