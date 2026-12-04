// The live handoff on the support page: asking for a person, the assistant
// silent while it is open, the agent's lines arriving without reopening, and
// ending it.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/support/data/support_assistant.dart';
import 'package:zad/features/support/data/support_live.dart';
import 'package:zad/features/support/presentation/help_support_screen.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';

import '../../support/quiet_household.dart';

class _Assistant implements SupportAssistant {
  final List<String> asked = <String>[];

  @override
  Future<String> ask(
    String question, {
    void Function()? onOutOfAttempts,
  }) async {
    asked.add(question);
    return 'رد المساعد';
  }
}

class _Live implements SupportLive {
  final StreamController<List<SupportLine>> feed =
      StreamController<List<SupportLine>>.broadcast();
  final List<String> said = <String>[];
  String? ticket;

  @override
  Stream<List<SupportLine>> lines() => feed.stream;

  @override
  Future<String?> openTicket() async => ticket;

  @override
  Future<void> start(List<({String text, bool isUser})> conversation) async =>
      ticket = 't1';

  @override
  Future<bool> say(String text) async {
    if (ticket == null) return false;
    said.add(text);
    return true;
  }

  @override
  Future<void> end() async => ticket = null;
}

SupportLine _line(int id, String sender, String body) => (
  id: id,
  ticketId: 't1',
  sender: sender,
  body: body,
  createdAt: DateTime.now(),
);

void main() {
  testWidgets('ask for a person, talk to them, then end', (tester) async {
    final assistant = _Assistant();
    final live = _Live();
    tester.view.physicalSize = const Size(400, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...quietOrbOverrides,
          adsAllowedProvider.overrideWithValue(false),
          supportAssistantProvider.overrideWithValue(assistant),
          supportLiveProvider.overrideWithValue(live),
        ],
        child: const MaterialApp(
          locale: Locale('ar'),
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: HelpSupportScreen(),
          ),
        ),
      ),
    );
    // The orb idles forever, so settle by time, not by quiet.
    Future<void> settle() => tester.pump(const Duration(milliseconds: 600));
    Future<void> send(String text) async {
      await tester.enterText(find.byType(TextField), text);
      await tester.tap(find.byTooltip('إرسال'));
      await settle();
    }

    await settle();
    live.feed.add(<SupportLine>[]);
    await tester.tap(find.text('موظف دلوقتي'));
    await settle();
    expect(find.text('بتتكلم دلوقتي مع موظف دعم'), findsOneWidget);

    await send('البنك واقف');
    expect(live.said, <String>['البنك واقف']);
    expect(assistant.asked, isEmpty);

    live.feed.add(<SupportLine>[
      _line(1, 'customer', 'البنك واقف'),
      _line(2, 'agent', 'جرّب دلوقتي'),
    ]);
    await settle();
    expect(find.text('موظف الدعم: جرّب دلوقتي'), findsOneWidget);
    expect(find.text('البنك واقف'), findsOneWidget);

    await tester.tap(find.text('إنهاء المحادثة'));
    await settle();
    expect(find.text('موظف دلوقتي'), findsOneWidget);

    await send('ازاي اضيف مصروف؟');
    expect(assistant.asked, <String>['ازاي اضيف مصروف؟']);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    await live.feed.close();
  });
}
