// «القائمة» in the bar (owner, 2026-12-04) opens the drawer, and at 360dp with
// the system font at 1.3x nothing in the bar overlaps or leaves the screen,
// right to left and left to right.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/app/shell/zad_bottom_nav_bar.dart';
import 'package:zad/app/shell/zad_tour.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';

import '../../support/fonts.dart';

void main() {
  setUpAll(loadZadFonts);

  for (final language in <String>['ar', 'en']) {
    testWidgets('$language: fits 360dp at 1.3x and opens the drawer', (
      tester,
    ) async {
      tester.view
        ..physicalSize = const Size(360, 640)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      var opened = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: ZadTheme.light(),
          locale: Locale(language),
          localizationsDelegates: ZadL10n.localizationsDelegates,
          supportedLocales: ZadL10n.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.3)),
            child: child!,
          ),
          home: Scaffold(
            bottomNavigationBar: ZadBottomNavBar(
              current: ZadNavDestination.home,
              onNavigate: (_) {},
              onOpenCamera: () {},
              onOpenVoice: () {},
              onOpenDrawer: () => opened++,
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);

      final context = tester.element(find.byType(ZadBottomNavBar));
      expect(
        Directionality.of(context),
        language == 'ar' ? TextDirection.rtl : TextDirection.ltr,
      );
      final l = context.l10n;
      expect(find.text(l.navMoney), findsNothing);

      // What each control draws: icon and label of a tab, the circle of the
      // mic and of the camera.
      Rect tab(String label) {
        final column = find
            .ancestor(of: find.text(label), matching: find.byType(Column))
            .first;
        final icon = find.descendant(of: column, matching: find.byType(Icon));
        return tester
            .getRect(icon)
            .expandToInclude(tester.getRect(find.text(label)));
      }

      Rect circle(GlobalKey key, double side) => Rect.fromCenter(
        center: tester.getCenter(find.byKey(key)),
        width: side,
        height: side,
      );

      final rects = <String, Rect>{
        l.navHome: tab(l.navHome),
        l.navMenu: tab(l.navMenu),
        l.navHomeStock: tab(l.navHomeStock),
        l.navMyFamily: tab(l.navMyFamily),
        'mic': circle(ZadTourKeys.mic, 52),
        'camera': circle(ZadTourKeys.camera, 46),
      };
      // The menu takes the first slot (the reading start), Home the second.
      final menuFirst = language == 'ar'
          ? rects[l.navMenu]!.center.dx > rects[l.navHome]!.center.dx
          : rects[l.navMenu]!.center.dx < rects[l.navHome]!.center.dx;
      expect(menuFirst, isTrue, reason: 'the menu must come before Home');
      const screen = Rect.fromLTWH(0, 0, 360, 640);
      final names = rects.keys.toList();
      for (var i = 0; i < names.length; i++) {
        final a = rects[names[i]]!;
        expect(screen.intersect(a), a, reason: '${names[i]} leaves the screen');
        for (final other in names.skip(i + 1)) {
          expect(
            a.overlaps(rects[other]!),
            isFalse,
            reason: '${names[i]} $a overlaps $other ${rects[other]}',
          );
        }
      }

      await tester.tap(find.text(l.navMenu));
      expect(opened, 1);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
