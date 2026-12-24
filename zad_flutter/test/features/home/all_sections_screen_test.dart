// «كل الأقسام»: one registry, every room has a section, a tap opens it.

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/components/zad_pressable.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/home/presentation/all_sections_screen.dart';
import 'package:zad/features/home/presentation/sections_grid.dart';

import '../../support/fonts.dart';

void main() {
  setUpAll(loadZadFonts);

  test('every room has a section and every id is unique', () {
    for (final g in ZadSectionGroup.values) {
      expect(zadSections.where((s) => s.group == g), isNotEmpty, reason: '$g');
    }
    final ids = zadSections.map((s) => s.id).toList();
    expect(ids.toSet().length, ids.length);
  });

  testWidgets('shows each room title; a tap opens its section', (tester) async {
    final opened = <String>[];
    final sections = <ZadSection>[
      for (final g in ZadSectionGroup.values)
        ZadSection(
          id: g.name,
          icon: Icons.circle,
          label: (_) => 'tile-${g.name}',
          accent: ZadSectionAccent.blue,
          group: g,
          open: (_) async => opened.add(g.name),
        ),
    ];
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: ZadTheme.light(),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: AllSectionsScreen(sections: sections),
          ),
        ),
      ),
    );
    final l10n = tester.element(find.byType(AllSectionsScreen)).l10n;
    for (final g in ZadSectionGroup.values) {
      await tester.scrollUntilVisible(find.text(g.label(l10n)), 200);
      expect(find.text(g.label(l10n)), findsOneWidget);
    }
    await tester.tap(find.text('tile-zad'));
    await tester.pump();
    expect(opened, <String>['zad']);
  });

  // «Commitmen/ts», «Yükümlülükl/er»: four tiles a row cut the names.
  for (final (width, scale) in <(double, double)>[(320, 1.3), (360, 1)]) {
    testWidgets('every name is whole at $width, text x$scale', (tester) async {
      tester.view
        ..physicalSize = Size(width, 9000)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      for (final locale in ZadL10n.supportedLocales) {
        await tester.pumpWidget(
          ProviderScope(
            key: ValueKey<Locale>(locale),
            child: MaterialApp(
              theme: ZadTheme.light(),
              locale: locale,
              supportedLocales: ZadL10n.supportedLocales,
              localizationsDelegates: ZadL10n.localizationsDelegates,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: AllSectionsScreen(
                sections: <ZadSection>[
                  for (final s in zadSections)
                    ZadSection(
                      id: s.id,
                      icon: s.icon,
                      label: s.label,
                      accent: s.accent,
                      group: s.group,
                      open: s.open,
                    ),
                ],
              ),
            ),
          ),
        );
        await tester.pump();
        final l10n = tester.element(find.byType(AllSectionsScreen)).l10n;
        for (final s in zadSections) {
          final name = s.label(l10n);
          final text = tester.renderObject<RenderParagraph>(
            find.descendant(
              of: find
                  .descendant(
                    of: find.byType(ZadPressable),
                    matching: find.text(name),
                  )
                  .first,
              matching: find.byType(RichText),
            ),
          );
          expect(
            text.getMinIntrinsicWidth(double.infinity),
            lessThanOrEqualTo(text.size.width + 0.5),
            reason: '$locale: «$name» is cut in the middle of a word',
          );
          expect(text.didExceedMaxLines, isFalse, reason: '$locale: $name');
        }
      }
    });
  }
}
