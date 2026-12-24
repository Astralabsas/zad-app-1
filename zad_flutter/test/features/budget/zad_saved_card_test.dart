import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_look.dart';
import 'package:zad/features/budget/presentation/zad_saved_card.dart';

void main() {
  final tokens = zadLookTokens(ZadLook.luxe);

  testWidgets('shows amount and currency', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ZadSavedCard(
            tokens: tokens,
            title: 'Saved',
            amount: '150.00',
            currency: 'SAR',
            reasons: const ['Reason 1'],
          ),
        ),
      ),
    );

    expect(find.textContaining('150.00'), findsOneWidget);
    expect(find.textContaining('SAR'), findsOneWidget);
  });

  testWidgets('shows only first 3 reasons when given 5', (tester) async {
    final reasons = [
      'Reason 1',
      'Reason 2',
      'Reason 3',
      'Reason 4',
      'Reason 5',
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ZadSavedCard(
            tokens: tokens,
            title: 'Saved',
            amount: '100',
            currency: 'SAR',
            reasons: reasons,
          ),
        ),
      ),
    );

    expect(find.text('Reason 1'), findsOneWidget);
    expect(find.text('Reason 2'), findsOneWidget);
    expect(find.text('Reason 3'), findsOneWidget);
    expect(find.text('Reason 4'), findsNothing);
    expect(find.text('Reason 5'), findsNothing);
  });

  testWidgets('onTap fires', (tester) async {
    var tapped = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ZadSavedCard(
            tokens: tokens,
            title: 'Saved',
            amount: '100',
            currency: 'SAR',
            reasons: const [],
            onTap: () => tapped = true,
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('saved-card')));
    expect(tapped, isTrue);
  });
}
