// Per-row highlight from app_command (5.12): pendingHighlightProvider stores
// the target across navigation, RowHighlightScope consumes and clears it once,
// HighlightableRow paints the tint only on the matching row, and clears cleanly
// after the duration.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/navigation/pending_highlight.dart';
import 'package:zad/shared/navigation/row_highlight.dart';

void main() {
  group('PendingHighlight', () {
    test('ask, take, takeAny and clear', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final notifier = c.read(pendingHighlightProvider.notifier);

      expect(c.read(pendingHighlightProvider), isNull);
      notifier.ask('inventory', '   ');
      expect(c.read(pendingHighlightProvider), isNull);

      notifier.ask('inventory', ' لبن ');
      expect(notifier.take('shopping'), isNull);
      expect(c.read(pendingHighlightProvider)?.name, 'لبن');
      expect(notifier.take('inventory'), 'لبن');
      expect(c.read(pendingHighlightProvider), isNull);

      notifier.ask('obligations', 'إيجار');
      expect(
        notifier.takeAny(const <String>{'subscriptions', 'obligations'}),
        'إيجار',
      );
      expect(c.read(pendingHighlightProvider), isNull);

      notifier
        ..ask('pharmacy', 'بنادول')
        ..clear();
      expect(c.read(pendingHighlightProvider), isNull);
    });
  });

  group('matchesHighlightName', () {
    test('matches case, substring and Arabic orthographic variants', () {
      expect(matchesHighlightName('Netflix Premium', 'netflix'), isTrue);
      expect(matchesHighlightName('أرز مصري', 'ارز'), isTrue);
      expect(matchesHighlightName('قهوة تركي', 'قهوه'), isTrue);
      expect(matchesHighlightName('لبن', 'سكر'), isFalse);
      expect(matchesHighlightName('لبن', '   '), isFalse);
    });
  });

  group('RowHighlightScope & HighlightableRow', () {
    Color? rowColor(WidgetTester tester, String text) {
      final container = tester.widget<AnimatedContainer>(
        find
            .ancestor(
              of: find.text(text),
              matching: find.byType(AnimatedContainer),
            )
            .first,
      );
      return (container.decoration! as BoxDecoration).color;
    }

    testWidgets('consumes, highlights matching row, and auto-clears', (
      tester,
    ) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      container
          .read(pendingHighlightProvider.notifier)
          .ask('inventory', 'لبن');

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: Scaffold(
              body: RowHighlightScope(
                screens: <String>{'inventory'},
                duration: Duration(milliseconds: 500),
                child: Column(
                  children: <Widget>[
                    HighlightableRow(
                      name: 'لبن كامل الدسم',
                      child: Text('لبن'),
                    ),
                    HighlightableRow(name: 'أرز', child: Text('أرز')),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      // Post-frame callback consumes the pending highlight.
      await tester.pump();
      await tester.pump();

      expect(container.read(pendingHighlightProvider), isNull);
      expect(rowColor(tester, 'لبن'), isNot(Colors.transparent));
      expect(rowColor(tester, 'أرز'), Colors.transparent);

      // After duration elapses, the highlight clears cleanly.
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      expect(rowColor(tester, 'لبن'), Colors.transparent);
    });

    testWidgets('reacts to a new highlight while already mounted via aliases', (
      tester,
    ) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: Scaffold(
              body: RowHighlightScope(
                screens: <String>{'shopping'},
                duration: Duration(milliseconds: 400),
                child: Column(
                  children: <Widget>[
                    HighlightableRow(
                      name: 'مياه',
                      aliases: <String>['إيلان', 'داساني'],
                      child: Text('مياه'),
                    ),
                    HighlightableRow(name: 'خبز', child: Text('خبز')),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(rowColor(tester, 'مياه'), Colors.transparent);

      container
          .read(pendingHighlightProvider.notifier)
          .ask('shopping', 'داساني');
      await tester.pump();
      await tester.pump();
      expect(container.read(pendingHighlightProvider), isNull);
      expect(rowColor(tester, 'مياه'), isNot(Colors.transparent));
      expect(rowColor(tester, 'خبز'), Colors.transparent);

      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(rowColor(tester, 'مياه'), Colors.transparent);
    });
  });
}
