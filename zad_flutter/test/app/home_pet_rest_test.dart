// Where Zado rests, on each tab of the bar, neither he nor his first bubble
// stands on a sum of money or on anything tappable.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:zad/app/shell/four_tab_map.dart';
import 'package:zad/app/shell/last_tab.dart';
import 'package:zad/app/shell/zad_pet_dock.dart';
import 'package:zad/app/zad_shell.dart';
import 'package:zad/core/design/zad_look.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/companion/application/go_bubble.dart';
import 'package:zad/shared/companion/application/pet_stage_provider.dart';
import 'package:zad/shared/companion/presentation/companion_pet.dart';

import '../support/fonts.dart';
import '../support/shell_harness.dart';

final RegExp _digit = RegExp('[0-9٠-٩]');

// The other tabs: any figure and anything that takes a tap.
bool _figureOrTappable(Widget w) => switch (w) {
  RichText() => _digit.hasMatch(w.text.toPlainText()),
  ButtonStyleButton() || IconButton() => true,
  InkResponse() => w.onTap != null || w.onLongPress != null,
  GestureDetector() => w.onTap != null,
  _ => false,
};

void main() {
  final harness = ShellHarness();

  setUpAll(() async {
    tz_data.initializeTimeZones();
    await initializeDateFormatting('ar');
    await initializeDateFormatting('en');
  });
  setUp(harness.open);

  bool money(Widget w) => switch (w.key) {
    ValueKey<String>(:final value) =>
      value == 'budget-amount' ||
          value.startsWith('budget-figure-') ||
          value == 'house-plate-office',
    _ => false,
  };

  bool button(Widget w) =>
      w is ButtonStyleButton ||
      w is IconButton ||
      switch (w.key) {
        ValueKey<String>(:final value) =>
          value.startsWith('house-room-') ||
              value == 'house-ask' ||
              value == 'house-ask-bubble' ||
              value == 'house-need',
        _ => false,
      };

  // money, inventory and a joined family are not here: their first screen has
  // no free spot for him.
  for (final tab in const <ZadNavDestination>[
    ZadNavDestination.home,
    ZadNavDestination.family,
  ]) {
    for (final look in ZadLook.values) {
      for (final size in const <Size>[Size(360, 800), Size(412, 915)]) {
        for (final lang in const <String>['ar', 'en']) {
          testWidgets('${tab.name} ${look.name} '
              '${size.width.toInt()} $lang', (tester) async {
            await loadZadFonts();
            tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
              const MethodChannel('zad/app'),
              (_) async => true,
            );
            tester.view
              ..physicalSize = size
              ..devicePixelRatio = 1;
            addTearDown(tester.view.reset);
            await tester.runAsync(() async {
              await harness.deviceBox.put('zad_look', look.name);
              await harness.deviceBox.delete(CompanionHeaderPet.micHintKey);
              await harness.deviceBox.delete('go_bubble_day');
              await saveLastTab(harness.deviceBox, tab, harness.now);
            });
            CompanionHeaderPet.resetNudge();
            final container = harness.container('user-1');
            addTearDown(container.dispose);
            final navigator = GlobalKey<NavigatorState>();
            await tester.pumpWidget(
              UncontrolledProviderScope(
                container: container,
                child: MaterialApp(
                  theme: ZadTheme.light(),
                  locale: Locale(lang),
                  supportedLocales: ZadL10n.supportedLocales,
                  localizationsDelegates: ZadL10n.localizationsDelegates,
                  navigatorKey: navigator,
                  navigatorObservers: <NavigatorObserver>[
                    container.read(petStageProvider).observer,
                  ],
                  builder: (_, child) =>
                      ZadPetDock(navigatorKey: navigator, child: child!),
                  home: const ZadShell(),
                ),
              ),
            );
            // The «تعالى نروح» pointer too: on, it opens with the mic's word.
            container.read(goBubbleProvider);
            for (var i = 0; i < 4; i++) {
              await tester.pump(const Duration(milliseconds: 500));
            }

            final pet = tester.getRect(
              find.byKey(const ValueKey<String>('pet-floating-drag')),
            );
            final bubble = tester.getRect(
              find.byKey(const ValueKey<String>('pet-header-bubble')),
            );
            final go = tester.getRect(
              find.byKey(const ValueKey<String>('go-bubble')),
            );
            final screen = Offset.zero & size;
            expect(screen.contains(bubble.topLeft), isTrue);
            expect(screen.contains(bubble.bottomRight), isTrue);

            final hits = <String>[];
            for (final finder in <Finder>[
              if (tab == ZadNavDestination.home) ...<Finder>[
                find.byWidgetPredicate(money),
                find.byWidgetPredicate(button),
              ] else
                find.byWidgetPredicate(_figureOrTappable),
            ]) {
              for (final element in finder.evaluate()) {
                // Zado's own bubbles are buttons too.
                var own = false;
                element.visitAncestorElements((a) {
                  own =
                      a.widget is CompanionFloatingPet ||
                      a.widget.key ==
                          const ValueKey<String>('pet-header-bubble');
                  return !own;
                });
                if (own) continue;
                final box = element.renderObject! as RenderBox;
                final rect = box.localToGlobal(Offset.zero) & box.size;
                for (final (name, mine) in <(String, Rect)>[
                  ('pet', pet),
                  ('bubble', bubble),
                  ('go bubble', go),
                ]) {
                  if (rect.overlaps(mine)) {
                    final w = element.widget;
                    final what = w is RichText ? w.text.toPlainText() : '';
                    hits.add(
                      '$name $mine on ${w.runtimeType} ${w.key} $what $rect',
                    );
                  }
                }
              }
            }
            expect(hits, isEmpty, reason: hits.join('\n'));

            await tester.pumpWidget(const SizedBox());
            await tester.pump(const Duration(seconds: 10));
          });
        }
      }
    }
  }
}
