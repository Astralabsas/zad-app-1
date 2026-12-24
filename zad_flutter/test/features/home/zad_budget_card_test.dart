/// Unit and widget tests for ZadBudgetCard.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_look.dart';
import 'package:zad/features/home/presentation/zad_budget_card.dart';

void main() {
  final defaultTokens = zadLookTokens(ZadLook.luxe);

  Widget buildSubject({
    ZadLookTokens? tokens,
    String title = 'متاح للصرف',
    String amount = '4,200',
    String currency = 'ر.س',
    double spentShare = 0.5,
    double todayShare = 0.4,
    String todayLabel = 'النهارده',
    List<(String, String)>? figures,
    String primaryLabel = 'إضافة',
    VoidCallback? onPrimary,
    String secondaryLabel = 'تفاصيل',
    VoidCallback? onSecondary,
    VoidCallback? onEdit,
    VoidCallback? onTap,
  }) {
    return MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: ZadBudgetCard(
            tokens: tokens ?? defaultTokens,
            title: title,
            amount: amount,
            currency: currency,
            spentShare: spentShare,
            todayShare: todayShare,
            todayLabel: todayLabel,
            figures:
                figures ??
                const [
                  ('المصروف', '2,100'),
                  ('المتبقي', '2,100'),
                  ('اليومي', '150'),
                ],
            primaryLabel: primaryLabel,
            onPrimary: onPrimary ?? () {},
            secondaryLabel: secondaryLabel,
            onSecondary: onSecondary ?? () {},
            editLabel: 'عدّل',
            onEdit: onEdit ?? () {},
            onTap: onTap,
          ),
        ),
      ),
    );
  }

  testWidgets(
    'renders title, amount, currency, todayLabel, figure labels and values',
    (tester) async {
      await tester.pumpWidget(buildSubject());

      expect(find.text('متاح للصرف'), findsOneWidget);
      expect(find.textContaining('4,200'), findsOneWidget);
      expect(find.textContaining('ر.س'), findsOneWidget);
      expect(find.text('النهارده'), findsOneWidget);
      expect(find.text('المصروف'), findsOneWidget);
      expect(find.text('2,100'), findsNWidgets(2));
      expect(find.text('المتبقي'), findsOneWidget);
      expect(find.text('اليومي'), findsOneWidget);
      expect(find.text('150'), findsOneWidget);
    },
  );

  testWidgets(
    'tapping budget-primary calls onPrimary once; budget-secondary calls '
    'onSecondary once',
    (tester) async {
      var primaryCount = 0;
      var secondaryCount = 0;

      await tester.pumpWidget(
        buildSubject(
          onPrimary: () => primaryCount++,
          onSecondary: () => secondaryCount++,
        ),
      );

      await tester.tap(find.byKey(const ValueKey('budget-primary')));
      expect(primaryCount, equals(1));
      expect(secondaryCount, equals(0));

      await tester.tap(find.byKey(const ValueKey('budget-secondary')));
      expect(primaryCount, equals(1));
      expect(secondaryCount, equals(1));
    },
  );

  testWidgets('the pencil edits, and does not open the details', (
    tester,
  ) async {
    var edits = 0;
    var opens = 0;
    await tester.pumpWidget(
      buildSubject(onEdit: () => edits++, onTap: () => opens++),
    );
    final pencil = find.byKey(const ValueKey<String>('budget-edit'));
    expect(find.byTooltip('عدّل'), findsOneWidget);
    expect(tester.getSize(pencil).shortestSide, greaterThanOrEqualTo(44));
    await tester.tap(pencil);
    expect((edits, opens), (1, 0));
  });

  testWidgets('spentShare 1.7 is clamped to 1.0; -0.2 gives 0.0', (
    tester,
  ) async {
    await tester.pumpWidget(buildSubject(spentShare: 1.7));

    var fillBox = tester.widget<FractionallySizedBox>(
      find.byKey(const ValueKey('budget-fill')),
    );
    expect(fillBox.widthFactor, equals(1.0));

    await tester.pumpWidget(buildSubject(spentShare: -0.2));

    fillBox = tester.widget<FractionallySizedBox>(
      find.byKey(const ValueKey('budget-fill')),
    );
    expect(fillBox.widthFactor, equals(0.0));
  });

  testWidgets(
    'for zadLookTokens(ZadLook.luxe) Container decoration gradient equals '
    'tokens.budgetFill colors',
    (tester) async {
      final luxeTokens = zadLookTokens(ZadLook.luxe);
      await tester.pumpWidget(buildSubject(tokens: luxeTokens));

      final container = tester.widget<Container>(
        find
            .descendant(
              of: find.byKey(const ValueKey('budget-card')),
              matching: find.byType(Container),
            )
            .first,
      );

      final decoration = container.decoration! as BoxDecoration;
      final gradient = decoration.gradient! as LinearGradient;
      expect(gradient.colors, equals(luxeTokens.budgetFill.colors));
    },
  );
}
