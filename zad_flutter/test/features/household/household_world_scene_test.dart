import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/features/household/presentation/household_world_scene.dart';
import 'package:zad/shared/worlds/world_scene.dart';

void main() {
  testWidgets('household scene renders and its loop disposes', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: WorldSceneCanvas(scene: HouseholdWorldScene.new)),
      ),
    );
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
    expect(find.byType(CustomPaint), findsWidgets);

    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });
}
