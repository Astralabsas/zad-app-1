// The sheets' shared head (E25): it arrives once and settles, holds still with
// reduced motion, and folds into one row where room is short — no overflow on
// a 360x640 phone with large text and the keyboard up.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/components/zad_empty_state.dart';
import 'package:zad/core/design/components/zad_idle_motion.dart';
import 'package:zad/core/design/components/zad_sheet_hero.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
import 'package:zad/core/design/zad_theme.dart';

const ValueKey<String> _artKey = ValueKey<String>('art');
const Widget _art = SizedBox.square(key: _artKey, dimension: 64);
const String _title = 'تعديل الرصيد';
const String _line =
    'اكتب رصيدك الحالي وزاد يمشي عليه: كل دخل بيزوّده وكل مصروف بينقّصه.';

void main() {
  void phone(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Future<void> pump(
    WidgetTester tester,
    Widget child, {
    bool still = false,
    double textScale = 1,
    double keyboard = 0,
  }) => tester.pumpWidget(
    MaterialApp(
      theme: ZadTheme.light(),
      builder: (context, app) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations: still,
          textScaler: TextScaler.linear(textScale),
          viewInsets: EdgeInsets.only(bottom: keyboard),
        ),
        child: app!,
      ),
      home: Directionality(
        textDirection: TextDirection.rtl,
        // As in a modal sheet: the keyboard's inset reaches the content.
        child: Scaffold(
          resizeToAvoidBottomInset: false,
          body: Builder(
            builder: (context) => Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.viewInsetsOf(context).bottom,
              ),
              child: child,
            ),
          ),
        ),
      ),
    ),
  );

  Widget sheet() => const SingleChildScrollView(
    padding: EdgeInsets.all(24),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ZadSheetHero(art: _art, title: _title, line: _line),
        TextField(),
      ],
    ),
  );

  double scaleOf(WidgetTester tester) => tester
      .widget<Transform>(
        find
            .ancestor(of: find.byKey(_artKey), matching: find.byType(Transform))
            .last,
      )
      .transform
      .getMaxScaleOnAxis();

  testWidgets('the entrance is finite and ends at full size', (tester) async {
    phone(tester, const Size(400, 900));
    await pump(tester, sheet());
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpAndSettle();
    expect(scaleOf(tester), closeTo(1, 0.001));
  });

  testWidgets('reduced motion shows it settled, with no ticker or timer', (
    tester,
  ) async {
    phone(tester, const Size(400, 900));
    ZadIdleMotion.loops = true;
    addTearDown(() => ZadIdleMotion.loops = false);
    await pump(tester, sheet(), still: true);
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
    expect(scaleOf(tester), closeTo(1, 0.001));
    // A pending timer would fail the test at its end.
  });

  testWidgets('a tall screen stacks the picture over the words', (
    tester,
  ) async {
    phone(tester, const Size(400, 900));
    await pump(tester, sheet());
    await tester.pumpAndSettle();
    expect(
      tester.getRect(find.byType(ZadHeroArt)).bottom,
      lessThanOrEqualTo(tester.getRect(find.text(_title)).top),
    );
    expect(tester.getSize(find.byType(ZadHeroArt)).height, 96);
  });

  testWidgets('360x640, text x1.3, keyboard up: one row, no overflow', (
    tester,
  ) async {
    phone(tester, const Size(360, 640));
    await pump(tester, sheet(), textScale: 1.3, keyboard: 300);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(ZadHeroArt)).height, 52);
    // Right to left: the picture leads, the words sit beside it.
    expect(
      tester.getRect(find.text(_title)).right,
      lessThanOrEqualTo(tester.getRect(find.byType(ZadHeroArt)).left),
    );
    await tester.ensureVisible(find.byType(TextField));
    await tester.pumpAndSettle();
    expect(
      tester.getRect(find.byType(TextField)).bottom,
      lessThanOrEqualTo(640 - 300),
    );
  });

  testWidgets('the keyboard folds the head of a tall screen too', (
    tester,
  ) async {
    phone(tester, const Size(400, 900));
    await pump(tester, sheet(), keyboard: 320);
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(ZadHeroArt)).height, 52);
  });

  testWidgets('an illustrated empty state draws the art, not the icon', (
    tester,
  ) async {
    phone(tester, const Size(360, 640));
    await pump(
      tester,
      const SingleChildScrollView(
        child: ZadEmptyState(
          art: _art,
          icon: ZadIcons.bank,
          title: _title,
          message: _line,
        ),
      ),
      textScale: 1.3,
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byKey(_artKey), findsOneWidget);
    expect(find.byIcon(ZadIcons.bank), findsNothing);
  });
}
