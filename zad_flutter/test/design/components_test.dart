// Behaviour, not pixels. The goldens next door are for looking at; these are
// the checks that should still fail a build on another machine.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/components/zad_empty_state.dart';
import 'package:zad/core/design/components/zad_pressable.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/zad_theme.dart';

void main() {
  Widget wrap(Widget child) => MaterialApp(
    theme: ZadTheme.light(),
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(body: Center(child: child)),
    ),
  );

  group('ZadPressable', () {
    testWidgets('buzzes on press down, not on the callback', (tester) async {
      // The tap is what the user is asking about; waiting for the work to
      // finish before answering makes the app feel like it missed the touch.
      final haptics = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            haptics.add(call.arguments as String? ?? '');
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );

      var taps = 0;
      await tester.pumpWidget(
        wrap(
          ZadPressable(
            onPressed: () => taps++,
            child: const SizedBox(width: 100, height: 100),
          ),
        ),
      );

      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(ZadPressable)),
      );
      await tester.pump();

      expect(haptics, hasLength(1), reason: 'no haptic on press down');
      expect(taps, 0, reason: 'the callback ran before the finger lifted');

      await gesture.up();
      await tester.pump();
      expect(taps, 1);
    });

    testWidgets('a null callback disables the feedback too', (tester) async {
      final haptics = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'HapticFeedback.vibrate') haptics.add('x');
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );

      await tester.pumpWidget(
        wrap(const ZadPressable(child: SizedBox(width: 100, height: 100))),
      );

      await tester.tap(find.byType(ZadPressable));
      await tester.pump();

      // A disabled surface that still shrinks and buzzes is telling the user it
      // did something.
      expect(haptics, isEmpty);
    });

    testWidgets('meets the minimum tap target when given one', (tester) async {
      await tester.pumpWidget(
        wrap(
          ZadPressable(
            onPressed: () {},
            child: const SizedBox(
              width: kZadMinTapTarget,
              height: kZadMinTapTarget,
            ),
          ),
        ),
      );
      final size = tester.getSize(find.byType(ZadPressable));
      expect(size.width, greaterThanOrEqualTo(kZadMinTapTarget));
      expect(size.height, greaterThanOrEqualTo(kZadMinTapTarget));
    });
  });

  group('ZadEmptyState', () {
    testWidgets('shows a glyph, a title and guidance', (tester) async {
      // The house rule: a list-backed screen never renders a blank body. A bare
      // empty list is indistinguishable from a failed load.
      await tester.pumpWidget(
        wrap(
          const ZadEmptyState(
            icon: ZadIcons.inventory,
            title: 'المخزن فاضي',
            message: 'صوّر فاتورة أو أضف أول حاجة.',
          ),
        ),
      );

      expect(find.byIcon(ZadIcons.inventory), findsOneWidget);
      expect(find.text('المخزن فاضي'), findsOneWidget);
      expect(find.text('صوّر فاتورة أو أضف أول حاجة.'), findsOneWidget);
    });

    testWidgets('carries at most the one action it was given', (tester) async {
      await tester.pumpWidget(
        wrap(
          ZadEmptyState(
            icon: ZadIcons.failed,
            title: 'تعذّر التحميل',
            message: 'جرّب تاني.',
            tone: ZadEmptyTone.problem,
            action: FilledButton(onPressed: () {}, child: const Text('إعادة')),
          ),
        ),
      );

      expect(find.byType(FilledButton), findsOneWidget);
    });
  });
}
