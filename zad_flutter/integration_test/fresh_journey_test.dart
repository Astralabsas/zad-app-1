// The whole journey with FRESH accounts on a real emulator against the REAL
// backend (plan M1.8 and M1.4). Each run creates two new accounts,
// qa-run-<RUN_ID>-a@zad-qa.invalid and -b (owner approved 21/12), and walks:
//
//   A  signs up through the real UI, finishes onboarding, reaches Today   (UI)
//   A  creates a family, B signs up and joins with the code, A accepts    (API)
//   A  types «محتاجين لبن، حد يجيبه وهو راجع» in the chat screen          (UI)
//   B  receives the errand and accepts it (API,
//      the same rpcs the app and Telegram use)
//   A  sees the result (API + UI)
//   A  opens every section, then taps the plan button on Today           (UI)
//
// Every screen is photographed («ZADSHOT|name», taken by .github/scripts/
// fresh_journey.sh) and a blank one fails its step. Results are
// «ZADFRESH|step|PASS/FAIL|detail» lines. A step that fails does not stop the
// run when a later step can still be tried. Needs ZAD_QA_URL and ZAD_QA_KEY
// (dart-define); no email or password: the password is random and never
// printed. Cloud only.

import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:integration_test/integration_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:zad/app/wiring/zad_wiring.dart';
import 'package:zad/app/zad_app.dart';
import 'package:zad/app/zad_shell.dart';
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/auth/presentation/auth_form_parts.dart';
import 'package:zad/features/chat/presentation/chat_screen.dart';
import 'package:zad/shared/navigation/shell_navigation.dart';

const String _url = String.fromEnvironment('ZAD_QA_URL');
const String _key = String.fromEnvironment('ZAD_QA_KEY');
const String _runIdDefine = String.fromEnvironment('ZAD_RUN_ID');

const String _ask = 'محتاجين لبن، حد يجيبه وهو راجع';
const String _plan = 'خطة بكرة: QA-B يجيب لبن الساعة ٦';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final runId = _runIdDefine.isNotEmpty
      ? _runIdDefine
      : DateTime.now().millisecondsSinceEpoch.toString();
  final l = zadL10nArabic;

  void result(String step, {required bool ok, String detail = ''}) =>
      debugPrintSynchronously(
        'ZADFRESH|$step|${ok ? 'PASS' : 'FAIL'}|${detail.replaceAll('|', '/')}',
      );

  testWidgets('fresh accounts: sign up, family, errand', (tester) async {
    if (_url.isEmpty || _key.isEmpty) {
      debugPrintSynchronously('ZADFRESH|setup|SKIPPED|no ZAD_QA secrets');
      return;
    }
    final rnd = Random.secure();
    final password =
        '${base64UrlEncode(List<int>.generate(18, (_) => rnd.nextInt(256)))}'
        'aA1!';
    final emailA = 'qa-run-$runId-a@zad-qa.invalid';
    final emailB = 'qa-run-$runId-b@zad-qa.invalid';
    final errors = <String>[];

    Future<void> settle([int frames = 16]) async {
      // Never pumpAndSettle: the scenes loop for ever. Real time passes here,
      // which is what the server's answers need.
      for (var i = 0; i < frames; i++) {
        await tester.pump(const Duration(milliseconds: 250));
      }
    }

    // A screen with no text, field, icon or image is blank.
    bool blank() =>
        find.byType(Text).evaluate().isEmpty &&
        find.byType(EditableText).evaluate().isEmpty &&
        find.byType(Icon).evaluate().isEmpty &&
        find.byType(Image).evaluate().isEmpty;

    // Photographs the screen and returns false when it is blank or a framework
    // error was thrown while it was drawn.
    Future<bool> shot(String name) async {
      debugPrintSynchronously('ZADSHOT|$name');
      await Future<void>.delayed(const Duration(milliseconds: 1500));
      final bad = blank() || errors.isNotEmpty;
      final why = errors.isNotEmpty ? errors.first : 'blank screen';
      errors.clear();
      if (bad) result('screen_$name', ok: false, detail: why);
      return !bad;
    }

    Future<bool> tapText(String text) async {
      final f = find.text(text).hitTestable();
      if (f.evaluate().isEmpty) return false;
      await tester.tap(f.first, warnIfMissed: false);
      await settle(4);
      return true;
    }

    Future<bool> until(bool Function() cond, {int seconds = 20}) async {
      for (var i = 0; i < seconds * 4; i++) {
        if (cond()) return true;
        await tester.pump(const Duration(milliseconds: 250));
      }
      return cond();
    }

    Map<String, dynamic> asMap(Object? r) => r is List && r.isNotEmpty
        ? asMap(r.first)
        : (r is Map ? Map<String, dynamic>.from(r) : <String, dynamic>{});

    wireZad();
    tz_data.initializeTimeZones();
    await initializeDateFormatting('ar');
    await initializeDateFormatting('en');
    await Hive.initFlutter();
    final store = await ZadLocalStore.open();
    await Supabase.initialize(url: _url, publishableKey: _key);
    final a = Supabase.instance.client;
    // Implicit flow: PKCE needs an async storage this bare client lacks.
    final b = SupabaseClient(
      _url,
      _key,
      authOptions: const AuthClientOptions(authFlowType: AuthFlowType.implicit),
    );

    final previous = FlutterError.onError;
    FlutterError.onError = (d) =>
        errors.add(d.exceptionAsString().split('\n').first);
    addTearDown(() => FlutterError.onError = previous);

    final container = ProviderContainer(
      overrides: [localStoreProvider.overrideWithValue(store)],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const ZadApp()),
    );
    await settle(8);

    // 1. A: welcome, sign-up form, onboarding, Today (the real UI).
    try {
      await shot('a_01_launch');
      // The launch moment lasts a few seconds, then the welcome carousel.
      await until(
        () => find.text(l.introSkip).evaluate().isNotEmpty,
        seconds: 25,
      );
      await shot('a_02_welcome');
      await tapText(l.introSkip);
      await settle(6);
      await shot('a_03_login');
      await tapText(l.authSignUpNow); // the switch row's action
      await settle(6);
      await shot('a_04_signup_form');

      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'QA A');
      await tester.enterText(fields.at(1), emailA);
      await tester.enterText(fields.last, password);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await settle(2);
      await tester.tap(find.byType(AuthMarketField), warnIfMissed: false);
      await settle(6);
      await tapText('مصر');
      await settle(4);
      final box = find.byType(Checkbox);
      if (box.evaluate().isNotEmpty) {
        await tester.tap(box.first, warnIfMissed: false);
        await settle(2);
      }
      await shot('a_05_signup_filled');
      await tester.tap(
        // ZadPrimaryButton is an ElevatedButton: a FilledButton finder was
        // empty and tester.tap threw StateError.
        find.widgetWithText(ElevatedButton, l.authSignUpTitle).last,
        warnIfMissed: false,
      );
      await settle(24);
      result(
        'a_signup',
        ok: a.auth.currentSession != null,
        detail: a.auth.currentSession != null
            ? 'session'
            : 'no session after sign-up',
      );

      // Onboarding: tap every choice, fill every empty field, press the green
      // button, until the shell shows. Each round is photographed.
      for (var round = 0; round < 8; round++) {
        if (find.byType(ZadShell).evaluate().isNotEmpty) break;
        await shot('a_06_onboarding_$round');
        // The permissions sheet: its green buttons open Android's settings,
        // which pauses the app and hangs the test.
        if (find.text(l.permLater).evaluate().isNotEmpty) {
          await tapText(l.permLater);
          await settle();
          continue;
        }
        for (final f in find.byType(TextField).evaluate().toList()) {
          final w = f.widget as TextField;
          if (w.controller != null && w.controller!.text.isEmpty) {
            await tester.enterText(find.byWidget(w), 'QA A');
          }
        }
        // By index, not by widget: a tap rebuilds the page and stales a widget.
        final chips = find.byType(ChoiceChip).evaluate().length;
        for (var i = 0; i < chips; i++) {
          final chip = find.byType(ChoiceChip);
          if (i >= chip.evaluate().length) break;
          await tester.ensureVisible(chip.at(i));
          await tester.tap(chip.at(i), warnIfMissed: false);
          await settle(1);
        }
        final next = find.byType(FilledButton).hitTestable();
        if (next.evaluate().isNotEmpty) {
          await tester.ensureVisible(next.last);
          await tester.tap(next.last, warnIfMissed: false);
        }
        await settle();
        // «later» on the first-steps page.
        await tapText(l.firstStepsLater);
      }
      final inShell = await until(
        () => find.byType(ZadShell).evaluate().isNotEmpty,
      );
      await settle(12);
      final today = await shot('a_07_today');
      result(
        'a_reaches_today',
        ok: inShell && today,
        detail: inShell ? 'shell shown' : 'shell not reached',
      );
    } on Object catch (e) {
      result('a_ui_flow', ok: false, detail: e.runtimeType.toString());
    }

    if (a.auth.currentSession == null) {
      // The UI sign-up did not land: make A by API so the rest can run.
      try {
        await a.auth.signUp(
          email: emailA,
          password: password,
          data: {'name': 'QA A', 'country': 'EG', 'currency': 'EGP'},
        );
        result('a_signup_fallback_api', ok: a.auth.currentSession != null);
      } on Object catch (e) {
        result(
          'a_signup_fallback_api',
          ok: false,
          detail: e.runtimeType.toString(),
        );
        return;
      }
    }

    // 2. Family: API, with each account's own session.
    String? handoff;
    try {
      final fam = asMap(
        await a.rpc<dynamic>('zad_create_family', params: {'p_alias': 'QA-A'}),
      );
      final code = fam['invite_code'] as String?;
      result(
        'a_creates_family',
        ok: code != null,
        detail: code == null ? 'no code' : 'code',
      );
      await b.auth.signUp(
        email: emailB,
        password: password,
        data: {'name': 'QA B', 'country': 'EG', 'currency': 'EGP'},
      );
      result('b_signup', ok: b.auth.currentSession != null);
      final join = asMap(
        await b.rpc<dynamic>(
          'zad_join_family',
          params: {'p_invite_code': code, 'p_alias': 'QA-B'},
        ),
      );
      result('b_joins_by_code', ok: join['request_id'] != null);
      final decide = asMap(
        await a.rpc<dynamic>(
          'zad_family_join_decide',
          params: {
            'p_request': join['request_id'],
            'p_approve': true,
            'p_kind': 'spouse',
          },
        ),
      );
      result(
        'a_accepts_b_as_adult',
        ok: decide['ok'] == true,
        detail: '$decide',
      );
      await tester.pump(const Duration(seconds: 1));

      // 3. A asks Zad in the real chat screen.
      final shellFound = find.byType(ZadShell);
      if (shellFound.evaluate().isNotEmpty) {
        Navigator.of(tester.element(shellFound.first)).push<void>(
          MaterialPageRoute<void>(builder: (_) => const ChatScreen()),
        );
        await settle(12);
        await shot('a_08_chat');
        Future<bool> say(String text) async {
          await tester.enterText(find.byType(TextField).last, text);
          await settle(2);
          final send = find.byTooltip(l.chatSend);
          if (send.evaluate().isNotEmpty) {
            await tester.tap(send.first, warnIfMissed: false);
          } else {
            await tester.testTextInput.receiveAction(TextInputAction.send);
          }
          return send.evaluate().isNotEmpty;
        }

        final sent = await say(_plan);
        // The day plan is the brain's reply text: wait for a reason word or
        // an approval card (up to 60s), then look. Informational only, the
        // model's wording is not deterministic.
        final replyShown = await until(
          () =>
              find
                  .byKey(const ValueKey<String>('proposal-confirm'))
                  .evaluate()
                  .isNotEmpty ||
              find
                  .byWidgetPredicate(
                    (w) =>
                        w is Text &&
                        ((w.data ?? '').contains('عشان') ||
                            (w.data ?? '').contains('لأن')),
                  )
                  .evaluate()
                  .isNotEmpty,
          seconds: 60,
        );
        final text = find
            .byType(Text)
            .evaluate()
            .map((e) => (e.widget as Text).data ?? '')
            .join(' ');
        final reason = text.contains('عشان') || text.contains('لأن');
        final options = RegExp(r'(١|1)[.\-)]').hasMatch(text) &&
            RegExp(r'(٢|2)[.\-)]').hasMatch(text);
        await shot('a_08b_chat_day_plan');
        // INFO only (always PASS): real model wording varies.
        result(
          'a_day_plan_reply_info',
          ok: true,
          detail: 'INFO reply=$replyShown reason=$reason options=$options',
        );
        final confirm = find.byKey(const ValueKey<String>('proposal-confirm'));
        if (confirm.evaluate().isNotEmpty) {
          await tester.tap(confirm.first, warnIfMissed: false);
        } else {
          await say('آه');
        }
        await settle(4);
        await shot('a_08c_chat_after_agree');
        result('a_sends_ask_in_chat_ui', ok: sent);
      } else {
        // The shell was never shown: send the same ask the chat sends.
        await a.functions.invoke(
          'zad-brain',
          body: {
            'action': 'agent_turn',
            'message': _ask,
            'language': 'ar',
            'history': <Object>[],
          },
        );
        result('a_sends_ask_fallback_api', ok: true, detail: 'shell not shown');
      }

      // 4. B gets the errand (poll as B: the model takes a few seconds).
      Future<void> pollB(int secs) async {
        for (var i = 0; i < secs && handoff == null; i++) {
          await tester.pump(const Duration(seconds: 1));
          final inbox = await b.rpc<dynamic>('zad_errand_inbox');
          if (inbox is List) {
            for (final e in inbox) {
              if (e is Map && '${e['status']}' != 'declined') {
                handoff = '${e['id']}';
              }
            }
          }
        }
      }

      await pollB(60);
      final viaPlan = handoff != null;
      if (handoff == null) {
        // Fallback: the plan did not make an errand, send the plain ask.
        await a.functions.invoke(
          'zad-brain',
          body: {
            'action': 'agent_turn',
            'message': _ask,
            'language': 'ar',
            'history': <Object>[],
          },
        );
        await pollB(90);
      }
      await shot('a_09_chat_after_ask');
      result(
        'b_gets_errand',
        ok: handoff != null,
        detail: handoff == null
            ? 'none after plan 60s + fallback ask 90s'
            : (viaPlan ? 'via day plan + agree' : 'via fallback ask'),
      );
    } on Object catch (e) {
      result('family_or_ask', ok: false, detail: e.runtimeType.toString());
    }

    // 5. B accepts; A sees the result.
    if (handoff != null) {
      try {
        final ans = await b.rpc<dynamic>(
          'zad_errand_answer',
          params: {'p_handoff': handoff, 'p_accept': true},
        );
        result('b_accepts', ok: '$ans'.contains('accepted'), detail: '$ans');
        final inboxA = await a.rpc<dynamic>('zad_errand_inbox');
        final seen =
            inboxA is List &&
            inboxA.any(
              (e) =>
                  e is Map && e['id'] == handoff && e['status'] == 'accepted',
            );
        result('a_sees_accepted_api', ok: seen);
        // The chat screen is still open on top: close it and look at Today.
        // skipOffstage: false, the shell under the chat route is offstage.
        final shellFound = find.byType(ZadShell, skipOffstage: false);
        if (shellFound.evaluate().isNotEmpty) {
          Navigator.of(tester.element(shellFound.first))
              .popUntil((r) => r.isFirst);
          await settle(20);
          final shown = find.text(l.errandStAccepted).evaluate().isNotEmpty;
          final ok = await shot('a_10_today_after_accept');
          result(
            'a_sees_accepted_ui',
            ok: shown && ok,
            detail: shown ? '' : 'accepted line not on Today',
          );
        }
        // shortcut: B's «جبته» sheet skipped, its amount field needs typed
        // money, so B answers through the rpc the sheet calls.
        final done = asMap(
          await b.rpc<dynamic>(
            'zad_errand_done',
            params: {
              'p_handoff': handoff,
              'p_paid_from': 'own',
              'p_amount': 30,
              'p_item': 'لبن',
              'p_qty': 1,
            },
          ),
        );
        result('b_marks_done', ok: done['status'] == 'done', detail: '$done');
        // The server row and the app must say the same: A reads the row.
        final row = await a
            .from('zad_agent_handoffs')
            .select('status, done_at')
            .eq('id', handoff!)
            .maybeSingle();
        final rowDone = row != null && row['done_at'] != null;
        result(
          'server_row_has_done_at',
          ok: rowDone,
          detail: row == null ? 'row not readable by A' : '${row['status']}',
        );
        final inboxDone = await a.rpc<dynamic>('zad_errand_inbox');
        final apiDone =
            inboxDone is List &&
            inboxDone.any(
              (e) => e is Map && e['id'] == handoff && e['status'] == 'done',
            );
        // A's Today refreshes on the next pull: make sure Today is on top.
        final shellNow = find.byType(ZadShell, skipOffstage: false);
        if (shellNow.evaluate().isNotEmpty) {
          Navigator.of(tester.element(shellNow.first))
              .popUntil((r) => r.isFirst);
        }
        await settle(20);
        final planShown = find.byKey(const ValueKey<String>('home-plan'))
            .evaluate()
            .isNotEmpty;
        final lineDone =
            find.text(l.errandStDone).evaluate().isNotEmpty ||
            find.text(l.errandStAgreed).evaluate().isNotEmpty;
        final shotOk = await shot('a_10b_today_after_done');
        result(
          'a_sees_done_ui_matches_server',
          ok: apiDone && rowDone && lineDone && shotOk,
          detail: 'api=$apiDone plan_card=$planShown line=$lineDone',
        );
      } on Object catch (e) {
        result(
          'b_accepts_or_a_sees',
          ok: false,
          detail: e.runtimeType.toString(),
        );
      }
    }
    // 6. Every section with this account's own data, then the plan's button.
    if (find.byType(ZadShell).evaluate().isNotEmpty) {
      for (final tab in ShellTab.values) {
        container.read(shellNavigationProvider.notifier).open(tab);
        await settle(20);
        await shot('b_${tab.name}');
        Navigator.of(tester.element(find.byType(ZadShell).first))
            .popUntil((r) => r.isFirst);
        await settle(4);
      }
      try {
        container.read(shellNavigationProvider.notifier).open(ShellTab.home);
        await settle(12);
        final start = find.byKey(const ValueKey<String>('home-plan-start'));
        final ask = find.byKey(const ValueKey<String>('home-plan-ask'));
        await until(
          () => start.evaluate().isNotEmpty || ask.evaluate().isNotEmpty,
        );
        final fresh = start.evaluate().isNotEmpty;
        final button = fresh
            ? find.descendant(of: start, matching: find.byType(FilledButton))
            : ask;
        await tester.ensureVisible(button);
        await settle(4);
        await shot('b_plan_card');
        await tester.tap(button);
        await settle(12);
        await shot('b_plan_in_chat');
        final text = fresh ? l.discExampleShare : l.homePlanAskText;
        result(
          'plan_button_fills_chat',
          ok: find.text(text).evaluate().isNotEmpty,
          detail: fresh ? 'no plan yet' : 'a plan is shown',
        );
      } on Object catch (e) {
        result(
          'plan_button_fills_chat',
          ok: false,
          detail: e.runtimeType.toString(),
        );
      }
    }
    // 7. Share-to-Zad (plan L1): text shared from another app lands in the
    // chat box. The native side is mocked: 'take' hands back the share, and
    // 'shared' is the nudge MainActivity sends when a new share arrives.
    try {
      const shared = 'QA موعد دكتور الأسنان بكرة الساعة ٥';
      const channel = MethodChannel('zad/share');
      final messenger = tester.binding.defaultBinaryMessenger
        ..setMockMethodCallHandler(
          channel,
          (call) async =>
              call.method == 'take' ? <String, Object?>{'text': shared} : null,
        );
      const nudge = MethodCall('shared');
      await messenger.handlePlatformMessage(
        'zad/share',
        const StandardMethodCodec().encodeMethodCall(nudge),
        (_) {},
      );
      await settle();
      final filled = find.textContaining('دكتور الأسنان').evaluate().isNotEmpty;
      await shot('a_11_shared_text');
      final shell = find.byType(ZadShell).evaluate().isNotEmpty;
      result(
        'share_text_prefills_chat',
        ok: filled,
        detail: filled
            ? ''
            : (shell ? 'text not in chat box' : 'shell not shown'),
      );
      messenger.setMockMethodCallHandler(channel, null);
    } on Object catch (e) {
      result('share_text', ok: false, detail: e.runtimeType.toString());
    }

    result('done', ok: true, detail: 'run $runId');
  }, timeout: const Timeout(Duration(minutes: 30)));
}
