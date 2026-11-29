import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lottie/lottie.dart';
import 'package:zad/core/design/components/zad_lottie.dart';

void main() {
  testWidgets('a missing animation draws the fallback', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ZadLottie(
            'assets/lottie/does_not_exist.json',
            size: 40,
            fallback: Text('fallback'),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('fallback'), findsOneWidget);
  });

  testWidgets('reduced motion stops the animation', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: Scaffold(
            body: ZadLottie('assets/lottie/lottie_empty_chat.json', size: 40),
          ),
        ),
      ),
    );
    await tester.pump();
    final lottie = tester.widget<Lottie>(find.byType(Lottie));
    expect(lottie.animate, isFalse);
  });
}
