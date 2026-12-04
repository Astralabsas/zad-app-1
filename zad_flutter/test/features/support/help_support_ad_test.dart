// One ad per AI request (owner, 11/11): the support assistant's answer
// carries an inline ad under it; before any answer, and on the failure text,
// there is none.

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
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
  }

  // Tear the screen down inside the test: the orb's blink timer must be
  // cancelled before the binding checks for pending timers.
  Future<void> leave(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('360dp: the title and its line wrap instead of being cut', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await ask(tester, 'تمام');
    for (final text in <String>[
      'مساعدة استخدام التطبيق',
      'أسئلة عامة — مش وصل لحسابك الشخصي',
    ]) {
      final paragraph = tester.renderObject<RenderParagraph>(find.text(text));
      final line = paragraph.getFullHeightForCaret(
        const TextPosition(offset: 0),
      );
      expect(paragraph.size.height, greaterThan(line * 1.5), reason: text);
      expect(
        tester.getRect(find.text(text)).bottom,
        lessThanOrEqualTo(tester.getRect(find.byType(AppBar)).bottom),
        reason: text,
      );
    }
    await leave(tester);
  });

  testWidgets('the assistant answer carries one inline ad', (tester) async {
    await ask(tester, 'دوس على الزرار الأخضر');
    expect(find.text('دوس على الزرار الأخضر'), findsOneWidget);
    expect(find.byType(ZadInlineAd), findsOneWidget);
    await leave(tester);
  });

  testWidgets('the failure text shows no ad', (tester) async {
    await ask(tester, SupportAssistant.fallback);
    expect(find.text(SupportAssistant.fallback), findsOneWidget);
    expect(find.byType(ZadInlineAd), findsNothing);
    await leave(tester);
  });
}
