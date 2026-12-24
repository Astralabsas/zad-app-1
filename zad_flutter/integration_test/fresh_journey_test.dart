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
//   A  presses what customers say is broken: meter photo, medicine photo,
//      expense, budget from its card, voice (UI, checked on the server).
//      The camera is faked with two drawn photos (test/support).
//   A  opens from Home: all sections, the explainer video, the guided tour (UI)
//
// Every screen is photographed («ZADSHOT|name», taken by .github/scripts/
// fresh_journey.sh) and a blank one fails its step. Results are
// «ZADFRESH|step|PASS/FAIL|detail» lines. A step that fails does not stop the
// run when a later step can still be tried. Needs ZAD_QA_URL and ZAD_QA_KEY
// (dart-define); no email or password: the password is random and never
// printed. Cloud only.

import 'dart:async';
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
import 'package:video_player/video_player.dart';
import 'package:zad/app/shell/zad_tour.dart';
import 'package:zad/app/wiring/zad_wiring.dart';
import 'package:zad/app/zad_app.dart';
import 'package:zad/app/zad_shell.dart';
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/auth/presentation/auth_form_parts.dart';
import 'package:zad/features/chat/presentation/chat_screen.dart';
import 'package:zad/features/home/presentation/all_sections_screen.dart';
import 'package:zad/features/home/presentation/sections_grid.dart';
import 'package:zad/features/settings/presentation/monthly_limit_sheet.dart';
import 'package:zad/features/transactions/presentation/quick_expense_sheet.dart';
import 'package:zad/shared/chat/application/chat_controller.dart';
import 'package:zad/shared/navigation/destinations.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/onboarding/presentation/explainer_video.dart';
import 'package:zad/shared/scan/data/receipt_scanner.dart';
import 'package:zad/shared/scan/domain/photo_purpose.dart';
import 'package:zad/shared/voice/application/voice_output_controller.dart';

import '../test/support/journey_photos.dart';

const String _url = String.fromEnvironment('ZAD_QA_URL');
const String _key = String.fromEnvironment('ZAD_QA_KEY');
const String _runIdDefine = String.fromEnvironment('ZAD_RUN_ID');

const String _ask = 'محتاجين لبن، حد يجيبه وهو راجع';

// Hands back one drawn photo, so no camera app has to be driven.
class _Camera implements ReceiptCamera {
  new(this.photo);

  final Uint8List photo;

  // How often the app asked for the camera: 0 means it never opened.
  int shots = 0;

  @override
  Future<Uint8List?> capture(
    ReceiptImageSource source, {
    PhotoPurpose? purpose,
  }) async {
    if (source == ReceiptImageSource.camera) shots++;
    return photo;
  }
}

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

    final meterCamera = _Camera(meterPhoto);
    final medicineCamera = _Camera(medicinePhoto);
    final container = ProviderContainer(
      overrides: [
        localStoreProvider.overrideWithValue(store),
        meterCameraProvider.overrideWithValue(meterCamera),
        receiptCameraProvider.overrideWithValue(medicineCamera),
      ],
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
        final input = find.byType(TextField).last;
        await tester.enterText(input, _ask);
        await settle(2);
        final send = find.byTooltip(l.chatSend);
        if (send.evaluate().isNotEmpty) {
          await tester.tap(send.first, warnIfMissed: false);
        } else {
          await tester.testTextInput.receiveAction(TextInputAction.send);
        }
        result('a_sends_ask_in_chat_ui', ok: send.evaluate().isNotEmpty);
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
      for (var i = 0; i < 90 && handoff == null; i++) {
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
      await shot('a_09_chat_after_ask');
      result(
        'b_gets_errand',
        ok: handoff != null,
        detail: handoff == null ? 'none in 90s' : '',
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
        // The chat screen may still be open: close it and look at Today.
        final shellFound = find.byType(ZadShell);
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
      } on Object catch (e) {
        result(
          'b_accepts_or_a_sees',
          ok: false,
          detail: e.runtimeType.toString(),
        );
      }
    }
    // 6. Share-to-Zad (plan L1): text shared from another app lands in the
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

    // 7. The buttons customers say do not work, pressed as a customer does.
    // A free account reads only 2 photos per 2 hours: one of each, once.
    BuildContext ctx() =>
        tester.element(find.byType(ZadShell, skipOffstage: false).first);

    Future<void> home() async {
      Navigator.of(ctx()).popUntil((r) => r.isFirst);
      await settle(8);
    }

    Finder key(String name) => find.byKey(ValueKey<String>(name));

    Future<bool> press(Finder f, {int seconds = 10}) async {
      final target = f.hitTestable();
      if (!await until(() => target.evaluate().isNotEmpty, seconds: seconds)) {
        return false;
      }
      await tester.tap(target.first, warnIfMissed: false);
      await settle(4);
      return true;
    }

    Future<void> scrollTo(Finder f) async {
      if (!await until(() => f.evaluate().isNotEmpty, seconds: 10)) return;
      await Scrollable.ensureVisible(tester.element(f.first), alignment: 0.5);
      await settle(2);
    }

    // The Telegram invitation opens by itself, once, while home is scrolled.
    Future<void> closeInvite() async {
      if (find.text(l.tgPromptTitle).evaluate().isEmpty) return;
      final later = find.text(l.commonNotNow);
      await scrollTo(later);
      await press(later);
    }

    // Home builds only what is near the screen: walk its list from the top.
    Future<bool> reveal(Finder f) async {
      final list = find.descendant(
        of: find.byKey(const PageStorageKey<String>('today')),
        matching: find.byType(Scrollable),
      );
      if (f.evaluate().isEmpty) {
        if (!await until(() => list.evaluate().isNotEmpty, seconds: 10)) {
          return false;
        }
        final at = tester.state<ScrollableState>(list.first).position
          ..jumpTo(0);
        for (var i = 0; i < 40; i++) {
          await settle(2);
          await closeInvite();
          if (f.evaluate().isNotEmpty || at.pixels >= at.maxScrollExtent) break;
          at.jumpTo(
            min(at.pixels + at.viewportDimension * 0.7, at.maxScrollExtent),
          );
        }
        if (f.evaluate().isEmpty) return false;
      }
      await scrollTo(f);
      await closeInvite();
      return true;
    }

    // The page's own arrow, or the cross of a full-screen one.
    Future<bool> comeBack(Finder page) async {
      final back = find.byWidgetPredicate(
        (w) => w is BackButton || w is CloseButton,
      );
      if (!await press(back)) return false;
      return await until(() => page.evaluate().isEmpty, seconds: 10);
    }

    // What the app said when it stopped, for the report.
    String said() => find
        .descendant(of: find.byType(SnackBar), matching: find.byType(Text))
        .evaluate()
        .map((e) => (e.widget as Text).data ?? '')
        .join(' ');

    Future<bool> onServer(Future<bool> Function() look) async {
      for (var i = 0; i < 20; i++) {
        if (await look()) return true;
        await tester.pump(const Duration(seconds: 1));
      }
      return false;
    }

    // [body] returns null when it passed, else where it stopped.
    Future<void> step(String name, Future<String?> Function() body) async {
      String? stopped;
      try {
        await home();
        stopped = await body();
      } on Object catch (e) {
        stopped = 'threw ${e.runtimeType}';
      }
      await shot('b_$name');
      result(name, ok: stopped == null, detail: stopped ?? '');
    }

    await step('meter_photo', () async {
      unawaited(ZadScreens.showGlucoseScreen(ctx()));
      await settle(12);
      await press(find.text(l.glTurnOn));
      if (!await press(key('page-camera'), seconds: 20)) {
        return 'no camera button on the glucose page';
      }
      if (!await press(key('pick-mg_dl'))) return 'the unit was not asked';
      if (!await until(() => meterCamera.shots > 0, seconds: 10)) {
        return 'the camera did not open ${said()}';
      }
      final confirm = find.text(l.glConfirmPhotoTitle);
      if (!await until(() => confirm.evaluate().isNotEmpty, seconds: 60)) {
        return 'no confirm dialog in 60s ${said()}';
      }
      if (!await press(find.text(l.glConfirmSave))) return 'cannot press save';
      final saved = await onServer(() async {
        final all = asMap(await a.rpc<dynamic>('zad_glucose_overview'));
        final readings = all['readings'];
        return readings is List &&
            readings.any((r) => r is Map && '${r['value']}'.startsWith('118'));
      });
      return saved ? null : 'no 118 reading on the server';
    });

    await step('medicine_photo', () async {
      unawaited(
        ZadScreens.showHouseholdSection(ctx(), HouseholdSection.pharmacy),
      );
      await settle(12);
      final before = medicineCamera.shots;
      if (!await press(key('page-camera'))) {
        return 'no camera button on the pharmacy page';
      }
      // One press: the sheet opens the camera by itself.
      if (!await until(() => medicineCamera.shots > before, seconds: 10)) {
        return 'the camera did not open ${said()}';
      }
      final review = find.text(l.phReviewTitle);
      if (!await until(() => review.evaluate().isNotEmpty, seconds: 60)) {
        return 'no review form in 60s ${said()}';
      }
      final save = find.widgetWithText(FilledButton, l.phSave);
      await scrollTo(save);
      if (!await press(save)) return 'cannot press save';
      final saved = await onServer(() async {
        final rows = await a.from('zad_pharmacy_items').select('name');
        return rows.any((r) {
          final name = '${r['name']}'.toLowerCase();
          return name.contains('concor') || name.contains('كونكور');
        });
      });
      return saved ? null : 'medicine not on the server ${said()}';
    });

    // A new account's home asks once for the month's balance.
    await step('first_balance', () async {
      final start = find.widgetWithText(FilledButton, l.gateStart);
      if (!await until(() => start.evaluate().isNotEmpty)) {
        return 'the balance question did not show';
      }
      await tester.enterText(find.byType(TextField).first, '5000');
      await settle(4);
      if (!await press(start)) return 'cannot press start';
      return await until(() => key('page-add').evaluate().isNotEmpty)
          ? null
          : 'home did not open after the balance';
    });

    await step('expense', () async {
      if (!await press(key('page-add'))) return 'no add button on home';
      final fields = find.descendant(
        of: find.byType(QuickExpenseSheet),
        matching: find.byType(TextField),
      );
      if (!await until(() => fields.evaluate().length >= 2, seconds: 10)) {
        return 'the expense sheet did not open';
      }
      await tester.enterText(fields.at(0), 'QA قهوة');
      await tester.enterText(fields.at(1), '35');
      await settle(4);
      if (!await press(find.text(l.commonSend))) return 'cannot press send';
      final saved = await onServer(() async {
        final rows = await a
            .from('zad_transactions')
            .select('amount')
            .eq('amount', 35);
        return rows.isNotEmpty;
      });
      return saved ? null : 'no 35 on the server ${said()}';
    });

    await step('budget_from_card', () async {
      await scrollTo(key('budget-edit'));
      if (!await press(key('budget-edit'))) return 'no edit button on the card';
      final field = find.descendant(
        of: find.byType(MonthlyLimitSheet),
        matching: find.byType(TextField),
      );
      if (!await until(() => field.evaluate().isNotEmpty, seconds: 10)) {
        return 'the budget sheet did not open';
      }
      await tester.enterText(field.first, '5000');
      await settle(4);
      final save = find.text(l.prfGoalSave);
      await scrollTo(save);
      if (!await press(save)) return 'cannot press save';
      final saved = await onServer(
        () async =>
            jsonEncode(await a.rpc<dynamic>('zad_view_money')).contains('5000'),
      );
      return saved ? null : 'zad_view_money has no 5000 ${said()}';
    });

    await step('voice', () async {
      if (!await press(key('page-voice'))) return 'no talk button on home';
      var spoke = false;
      final sub = container.listen(
        voiceOutputControllerProvider.select((v) => v.stage),
        (_, stage) => spoke = spoke || stage == VoiceOutputStage.speaking,
      );
      try {
        final before = container.read(chatControllerProvider).messages.length;
        final chip = find.text(l.voiceChipLeft);
        await scrollTo(chip);
        if (!await press(chip)) return 'no ready question in the voice sheet';
        bool answered() {
          final chat = container.read(chatControllerProvider);
          return chat.messages.length > before &&
              !chat.isAwaitingReply &&
              !chat.messages.last.isUser;
        }

        if (!await until(answered, seconds: 75)) return 'no reply in 75s';
        final error = container.read(chatControllerProvider).error;
        if (error != null) return 'reply failed: ${error.runtimeType}';
        // The audio is synthesized after the text lands.
        final heard = await until(() => spoke, seconds: 30);
        result(
          'voice_sound',
          ok: heard,
          detail: heard ? '' : 'never reached speaking',
        );
        return null;
      } finally {
        sub.close();
      }
    });

    await step('home_sections', () async {
      final grid = await reveal(find.byType(SectionsGrid));
      final button = key('today-all-sections');
      if (!await reveal(button)) return 'no today-all-sections key on home';
      if (!await press(button)) return 'cannot press all sections';
      final page = find.byType(AllSectionsScreen);
      if (!await until(() => page.evaluate().isNotEmpty, seconds: 10)) {
        return 'the all-sections page did not open';
      }
      await shot('b_home_sections_open');
      if (!await comeBack(page)) return 'cannot come back from all sections';
      return grid ? null : 'no sections grid on home (the button worked)';
    });

    await step('home_video', () async {
      final button = key('home-video');
      if (!await reveal(button)) return 'no home-video key on home';
      if (!await press(button)) return 'cannot press the video button';
      final page = find.byType(ExplainerVideoScreen);
      if (!await until(() => page.evaluate().isNotEmpty, seconds: 10)) {
        return 'the video page did not open';
      }
      final player = find.byType(VideoPlayer);
      final played = await until(
        () =>
            player.evaluate().isNotEmpty &&
            tester.widget<VideoPlayer>(player).controller.value.position >
                Duration.zero,
      );
      await shot('b_home_video_open');
      if (!await comeBack(page)) return 'cannot come back from the video';
      return played ? null : 'the video did not play';
    });

    await step('home_tour', () async {
      final button = key('home-tour');
      if (!await reveal(button)) return 'no home-tour key on home';
      if (!await press(button)) return 'cannot press the tour button';
      final tour = find.byType(ZadTourOverlay);
      if (!await until(() => tour.evaluate().isNotEmpty, seconds: 10)) {
        return 'the tour did not start';
      }
      await settle(4);
      await shot('b_home_tour_open');
      if (!await press(find.text(l.tourSkip))) return 'no skip on the tour';
      final closed = await until(() => tour.evaluate().isEmpty, seconds: 10);
      return closed ? null : 'the tour did not close';
    });

    result('done', ok: true, detail: 'run $runId');
  }, timeout: const Timeout(Duration(minutes: 30)));
}
