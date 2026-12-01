// E25 home polish: on a 360dp phone with text x1.3, in Arabic and English,
// the sections' names and the two small cards' names show whole, the cards are
// equally tall, and the quiet day carries a drawing.

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/components/zad_sheet_hero.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/home/presentation/home_today_card.dart';
import 'package:zad/features/home/presentation/metrics_duo.dart';
import 'package:zad/features/home/presentation/sections_grid.dart';
import 'package:zad/shared/budget/application/budget_controller.dart';
import 'package:zad/shared/subscriptions/application/subscriptions_controller.dart';
import 'package:zad/shared/worlds/world_card.dart';

import '../../support/fonts.dart';
import '../../support/quiet_household.dart';

class _Subs extends SubscriptionsController {
  @override
  SubscriptionsView build() =>
      SubscriptionsView(items: const [], today: DateTime.utc(2026, 9, 25));

  @override
  Future<void> refresh({bool force = false}) async {}
}

class _Budget extends BudgetController {
  @override
  BudgetView build() => const BudgetView();

  @override
  Future<void> refresh({bool force = false}) async {}
}

void main() {
  setUpAll(loadZadFonts);

  Future<void> pump(WidgetTester tester, Locale locale, Widget child) async {
    tester.view
      ..physicalSize = const Size(360, 2400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          nowProvider.overrideWithValue(() => DateTime.utc(2026, 9, 25, 12)),
          ...quietHouseholdOverrides,
          subscriptionsControllerProvider.overrideWith(_Subs.new),
          budgetControllerProvider.overrideWith(_Budget.new),
        ],
        child: MaterialApp(
          theme: ZadTheme.light(),
          locale: locale,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          supportedLocales: ZadL10n.supportedLocales,
          builder: (context, app) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.3)),
            child: app!,
          ),
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(ZadSpacing.gutter),
              child: child,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// The text is whole: not cut, at most [lines] lines, no word broken.
  void expectWhole(WidgetTester tester, String text, {int lines = 2}) {
    final paragraph = tester.renderObject<RenderParagraph>(
      find.descendant(of: find.text(text), matching: find.byType(RichText)),
    );
    expect(paragraph.didExceedMaxLines, isFalse, reason: text);
    final tops = <double>{
      for (final box in paragraph.getBoxesForSelection(
        TextSelection(baseOffset: 0, extentOffset: text.length),
      ))
        (box.top / 8).roundToDouble(),
    };
    expect(tops.length, lessThanOrEqualTo(lines), reason: text);
    var start = 0;
    for (final word in text.split(' ')) {
      final boxes = paragraph.getBoxesForSelection(
        TextSelection(baseOffset: start, extentOffset: start + word.length),
      );
      expect(
        <double>{for (final b in boxes) (b.top / 8).roundToDouble()},
        hasLength(1),
        reason: '"$word" of "$text" is split',
      );
      start += word.length + 1;
    }
  }

  for (final code in <String>['ar', 'en']) {
    testWidgets('$code: every world name shows whole in its tile', (
      tester,
    ) async {
      await pump(
        tester,
        Locale(code),
        const ZadWorldCard(child: SectionsGrid()),
      );
      final l10n = tester.element(find.byType(SectionsGrid)).l10n;
      await tester.tap(find.text(l10n.sectionsAll(zadSections.length)));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final tiles = find.byType(SectionTile);
      expect(tiles, findsNWidgets(zadSections.length));
      for (var i = 0; i < zadSections.length; i++) {
        final tile = tester.widget<SectionTile>(tiles.at(i));
        final name = tile.section.label(l10n);
        final text = find.descendant(
          of: tiles.at(i),
          matching: find.text(name),
        );
        expectWhole(tester, name);
        final box = tester.getRect(tiles.at(i));
        expect(tester.getRect(text).left, greaterThanOrEqualTo(box.left - 0.5));
        expect(tester.getRect(text).right, lessThanOrEqualTo(box.right + 0.5));
      }
    });

    testWidgets('$code: the two small cards name themselves whole, level', (
      tester,
    ) async {
      await pump(
        tester,
        Locale(code),
        HomeMetricsDuo(
          spendable: 3000,
          daysLeft: 14,
          currency: 'EGP',
          payday: DateTime.utc(2026, 10, 16),
        ),
      );
      final l10n = tester.element(find.byType(HomeMetricsDuo)).l10n;
      expect(tester.takeException(), isNull);
      expectWhole(tester, l10n.metricsSafeDaily);
      expectWhole(tester, l10n.metricsToPayday);
      final cards = find.descendant(
        of: find.byType(HomeMetricsDuo),
        matching: find.byType(AnimatedContainer),
      );
      expect(cards, findsNWidgets(2));
      expect(
        tester.getSize(cards.first).height,
        tester.getSize(cards.last).height,
      );
    });

    testWidgets('$code: a quiet day is drawn, with the same words', (
      tester,
    ) async {
      await pump(tester, Locale(code), const HomeTodayCard());
      final l10n = tester.element(find.byType(HomeTodayCard)).l10n;
      expect(tester.takeException(), isNull);
      expect(find.byType(ZadHeroArt), findsOneWidget);
      expect(find.text(l10n.homeTodayEmpty), findsOneWidget);
      expect(find.text(l10n.homeTodayEmptyHint), findsOneWidget);
    });
  }
}
