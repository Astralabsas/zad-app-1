// One ad per AI request (owner, 11/11): the support assistant's answer
// carries an inline ad under it; before any answer, and on the failure text,
// there is none.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/support/data/support_assistant.dart';
import 'package:zad/features/support/presentation/help_support_screen.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/ads/presentation/inline_ad.dart';

import '../../support/quiet_household.dart';

class _Assistant implements SupportAssistant {
  new(this.reply);

  final String reply;

  @override
  Future<String> ask(
    String question, {
    void Function()? onOutOfAttempts,
  }) async => reply;
}

void main() {
  Future<void> ask(WidgetTester tester, String reply) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...quietOrbOverrides,
          adsAllowedProvider.overrideWithValue(false),
          supportAssistantProvider.overrideWithValue(_Assistant(reply)),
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
    expect(find.byType(ZadInlineAd), findsNothing);
    await tester.enterText(find.byType(TextField), 'ازاي اضيف مصروف؟');
    await tester.tap(find.byTooltip('إرسال'));
    // The orb idles forever, so settle by time, not by quiet.
    await tester.pump(const Duration(milliseconds: 600));
    // The scroll to the newest message runs after that frame.
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 50));
  }

  // Tear the screen down inside the test: the orb's blink timer must be
  // cancelled before the binding checks for pending timers.
  Future<void> leave(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('360dp at 1.3 text: the composer stays in view', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await ask(tester, 'تمام');
    // The title scrolled away with the header; the composer did not.
    final field = tester.getRect(find.byType(TextField));
    expect(field.right, lessThanOrEqualTo(360));
    expect(field.bottom, lessThanOrEqualTo(800));
    expect(tester.takeException(), isNull);
    await leave(tester);
  });

  testWidgets('keyboard open: the composer sits above it, still visible', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.reset);
    await ask(tester, 'تمام');
    final field = tester.getRect(find.byType(TextField));
    expect(field.bottom, lessThanOrEqualTo(800 - 300));
    expect(field.top, greaterThanOrEqualTo(0));
    expect(find.byTooltip('إرسال'), findsOneWidget);
    await leave(tester);
  });

  testWidgets('sending adds the message and the list scrolls to the end', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await ask(tester, 'رد طويل ' * 40);
    for (var i = 0; i < 3; i++) {
      await tester.enterText(find.byType(TextField), 'سؤال رقم $i');
      await tester.tap(find.byTooltip('إرسال'));
      await tester.pump(const Duration(milliseconds: 900));
    }
    final scrollable = tester.state<ScrollableState>(
      find
          .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(scrollable.position.maxScrollExtent, greaterThan(0));
    expect(scrollable.position.pixels, scrollable.position.maxScrollExtent);
    expect(find.text('سؤال رقم 2'), findsOneWidget);
    await leave(tester);
  });

  testWidgets('the assistant answer carries one inline ad', (tester) async {
    await ask(tester, 'دوس على الزرار الأخضر');
    expect(find.text('دوس على الزرار الأخضر'), findsOneWidget);
    expect(find.byType(ZadInlineAd), findsOneWidget);
    // Ads are not allowed here: the widget takes no room and draws no label.
    expect(tester.getSize(find.byType(ZadInlineAd)).height, 0);
    await leave(tester);
  });

  testWidgets('the failure text shows no ad', (tester) async {
    await ask(tester, zadL10nArabic.supFallback);
    expect(find.text(zadL10nArabic.supFallback), findsOneWidget);
    expect(find.byType(ZadInlineAd), findsNothing);
    await leave(tester);
  });
}
