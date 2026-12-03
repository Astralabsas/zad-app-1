// The statement world never draws a curve that is not built from real data.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/features/statement/presentation/statement_world_scene.dart';

Future<void> _pumpScene(WidgetTester tester, List<double> series) async {
  await tester.pumpWidget(
    Center(
      child: SizedBox(
        width: 430,
        height: 300,
        child: CustomPaint(
          painter: StatementWorldScene(
            const AlwaysStoppedAnimation<double>(0.5),
            const AlwaysStoppedAnimation<double>(1),
            series,
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('empty series draws no curve', (tester) async {
    await _pumpScene(tester, const <double>[]);
    final painter = tester.renderObject(find.byType(CustomPaint));

    expect(painter, isNot(paints..path()));
  });

  testWidgets('single point draws no curve', (tester) async {
    await _pumpScene(tester, const <double>[0.4]);
    final painter = tester.renderObject(find.byType(CustomPaint));

    expect(painter, isNot(paints..path()));
  });

  testWidgets('three points draw a path', (tester) async {
    await _pumpScene(tester, const <double>[0.2, 0.6, 0.4]);
    final painter = tester.renderObject(find.byType(CustomPaint));

    expect(painter, paints..path());
  });
}
