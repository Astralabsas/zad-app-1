import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_look.dart';
import 'package:zad/core/design/zad_section_page.dart';

void main() {
  final tokens = zadLookTokens(ZadLook.luxe);

  testWidgets('siblings render and tapping one calls onSibling with id', (
    tester,
  ) async {
    String? tappedId;
    const siblings = [
      ZadSectionSibling(id: 's1', label: 'Section 1', icon: Icons.home),
      ZadSectionSibling(id: 's2', label: 'Section 2', icon: Icons.work),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: ZadSectionPage(
          tokens: tokens,
          title: 'Main Title',
          siblings: siblings,
          currentId: 's1',
          onSibling: (id) => tappedId = id,
        ),
      ),
    );

    expect(find.text('Section 1'), findsOneWidget);
    expect(find.text('Section 2'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('sibling-s2')));
    expect(tappedId, equals('s2'));
  });

  testWidgets('figures render correctly', (tester) async {
    const figures = [
      ZadSectionFigure(label: 'Total Expenses', value: '1,200 SAR'),
      ZadSectionFigure(label: 'Remaining Budget', value: '450 SAR'),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: ZadSectionPage(
          tokens: tokens,
          title: 'Overview',
          siblings: const [],
          currentId: '',
          onSibling: (_) {},
          figures: figures,
        ),
      ),
    );

    expect(find.byKey(const ValueKey('figure-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('figure-1')), findsOneWidget);
    expect(find.text('1,200 SAR'), findsOneWidget);
    expect(find.text('Total Expenses'), findsOneWidget);
    expect(find.text('450 SAR'), findsOneWidget);
    expect(find.text('Remaining Budget'), findsOneWidget);
  });

  testWidgets(
    'action button present only when actionLabel and onAction both set',
    (tester) async {
      var actionFired = false;

      await tester.pumpWidget(
        MaterialApp(
          home: ZadSectionPage(
            tokens: tokens,
            title: 'Action Page',
            siblings: const [],
            currentId: '',
            onSibling: (_) {},
            actionLabel: 'Submit',
          ),
        ),
      );
      expect(find.byKey(const ValueKey('section-action')), findsNothing);

      await tester.pumpWidget(
        MaterialApp(
          home: ZadSectionPage(
            tokens: tokens,
            title: 'Action Page',
            siblings: const [],
            currentId: '',
            onSibling: (_) {},
            onAction: () {},
          ),
        ),
      );
      expect(find.byKey(const ValueKey('section-action')), findsNothing);

      await tester.pumpWidget(
        MaterialApp(
          home: ZadSectionPage(
            tokens: tokens,
            title: 'Action Page',
            siblings: const [],
            currentId: '',
            onSibling: (_) {},
            actionLabel: 'Submit',
            onAction: () => actionFired = true,
          ),
        ),
      );
      expect(find.byKey(const ValueKey('section-action')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('section-action')));
      expect(actionFired, isTrue);
    },
  );
}
