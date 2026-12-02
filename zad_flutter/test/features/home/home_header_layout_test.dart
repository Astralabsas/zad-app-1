// E26b: the owner's phone showed the greeting clipped at the top and the word
// «زادية» in the top bar. «زادية» was «زاد» and the start of «الرئيسية»
// printed on top of each other while the large title folded. This holds the
// header (top bar + greeting) to a 360x640 phone at text scale 1.3 with a
// status bar: no overflow, no overlap, nothing outside its box.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/app/shell/zad_chrome.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/worlds/world_scaffold.dart';
import 'package:zad/shared/worlds/zad_world.dart';

import '../../support/fonts.dart';
import '../../support/quiet_household.dart';

class _Quiet extends CustomPainter {
  new(this.loop) : super(repaint: loop);
  final Animation<double> loop;
  @override
  void paint(Canvas canvas, Size size) {}
  @override
  bool shouldRepaint(_Quiet old) => false;
}

void main() {
  setUpAll(loadZadFonts);

  testWidgets('the home header fits 360x640 at text scale 1.3', (tester) async {
    tester.view
      ..physicalSize = const Size(360, 640)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final fold = ValueNotifier<double>(0);
    addTearDown(fold.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: quietOrbOverrides,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ZadTheme.light(),
          locale: const Locale('ar'),
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: const TextScaler.linear(1.3),
              padding: const EdgeInsets.only(top: 28),
              viewPadding: const EdgeInsets.only(top: 28),
            ),
            child: child!,
          ),
          home: Scaffold(
            body: Column(
              children: <Widget>[
                ZadTopHeader(
                  title: 'الرئيسية',
                  onOpenDrawer: () {},
                  onNotifications: () {},
                  onAvatar: () {},
                  fold: fold,
                ),
                const Expanded(
                  child: ZadWorldScaffold(
                    world: ZadWorld.home,
                    showBack: false,
                    title: 'ليلة هادية يا ميرو',
                    stateLine: 'متاح 1,000 ج.م · 5 يوم',
                    scene: _Quiet.new,
                    slivers: <Widget>[],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);

    final headerBottom = tester.getBottomLeft(find.byType(ZadTopHeader)).dy;
    final greeting = tester.getRect(find.text('ليلة هادية يا ميرو'));
    expect(
      greeting.top,
      greaterThanOrEqualTo(headerBottom),
      reason: 'the greeting starts under the top bar, not inside it',
    );
    expect(
      greeting.top - headerBottom,
      greaterThanOrEqualTo(16),
      reason: 'room above the heavy title for its ascenders',
    );
    expect(greeting.left, greaterThanOrEqualTo(0));
    expect(greeting.right, lessThanOrEqualTo(360));

    // The greeting's line box is at least its font's own height at this
    // scale, so the glyphs are not drawn outside the box a clip then cuts.
    final lines = (greeting.height / (34 * 1.3 * 39 / 34)).round();
    expect(greeting.height, greaterThanOrEqualTo(lines * 39 * 1.3 - 1));
    expect(lines, lessThanOrEqualTo(2));

    // While the large title folds, «زاد» and the tab's name are never both
    // drawn, and neither is drawn over the carrot.
    // The two words of the bar, not the large title under it.
    Finder inBar(String t) =>
        find.descendant(of: find.byType(FittedBox), matching: find.text(t));
    final carrot = tester.getRect(find.byType(SvgPicture).first);
    for (var i = 0; i <= 10; i++) {
      fold.value = i / 10;
      await tester.pump();
      expect(tester.takeException(), isNull, reason: 'overflow at fold $i/10');
      final shown = <String>[
        for (final t in <String>['زاد', 'الرئيسية'])
          for (final o in tester.widgetList<Opacity>(
            find.ancestor(of: inBar(t), matching: find.byType(Opacity)),
          ))
            if (o.opacity > 0.01) t,
      ];
      expect(
        shown.toSet().length,
        lessThanOrEqualTo(1),
        reason: 'two words drawn over each other at fold $i/10: $shown',
      );
      final brand = tester.getRect(inBar('زاد'));
      expect(
        brand.overlaps(carrot),
        isFalse,
        reason: '«زاد» sits over its icon at fold $i/10',
      );
    }
  });
}
