import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/features/intelligence/presentation/pulse_tile.dart';

void main() {
  testWidgets('tapping the tile calls onTap once', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PulseTile(
            label: 'المصاريف',
            value: '1200',
            onTap: () => taps++,
          ),
        ),
      ),
    );
    await tester.tap(find.text('1200'));
    await tester.pump();
    expect(taps, 1);
  });

  testWidgets('a tile with no action does nothing when tapped', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: PulseTile(label: 'المصاريف', value: '1200', onTap: null),
        ),
      ),
    );
    await tester.tap(find.text('1200'));
    await tester.pump();
    expect(find.text('1200'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
