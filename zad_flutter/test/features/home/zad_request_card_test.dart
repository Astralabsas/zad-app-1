import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_look.dart';
import 'package:zad/features/home/presentation/zad_request_card.dart';

void main() {
  final tokens = zadLookTokens(ZadLook.luxe);

  testWidgets('shows from, message, and status', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ZadRequestCard(
            tokens: tokens,
            from: 'كريم',
            message: 'طلب شراء مستلزمات',
            status: 'مستني رد كريم',
          ),
        ),
      ),
    );

    expect(find.text('كريم'), findsOneWidget);
    expect(find.text('طلب شراء مستلزمات'), findsOneWidget);
    expect(find.text('مستني رد كريم'), findsOneWidget);
  });

  testWidgets('shows no buttons when onAccept is null', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ZadRequestCard(
            tokens: tokens,
            from: 'كريم',
            message: 'طلب شراء مستلزمات',
            status: 'مستني رد كريم',
          ),
        ),
      ),
    );

    expect(find.byKey(const ValueKey('request-accept')), findsNothing);
    expect(find.byKey(const ValueKey('request-decline')), findsNothing);
  });

  testWidgets('tapping accept and decline fires callbacks', (tester) async {
    var acceptTapped = false;
    var declineTapped = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ZadRequestCard(
            tokens: tokens,
            from: 'كريم',
            message: 'طلب شراء مستلزمات',
            status: 'مستني رد كريم',
            acceptLabel: 'قبول',
            onAccept: () => acceptTapped = true,
            declineLabel: 'رفض',
            onDecline: () => declineTapped = true,
          ),
        ),
      ),
    );

    expect(find.byKey(const ValueKey('request-accept')), findsOneWidget);
    expect(find.byKey(const ValueKey('request-decline')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('request-accept')));
    expect(acceptTapped, isTrue);

    await tester.tap(find.byKey(const ValueKey('request-decline')));
    expect(declineTapped, isTrue);
  });
}
