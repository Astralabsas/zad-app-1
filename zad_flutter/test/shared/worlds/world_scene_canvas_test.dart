import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/worlds/world_scene.dart';

void main() {
  Widget host({required bool reduceMotion}) => MediaQuery(
    data: MediaQueryData(disableAnimations: reduceMotion),
    child: const MaterialApp(
      home: Scaffold(body: WorldSceneCanvas(scene: _DotScene.new)),
    ),
  );

  testWidgets('loops while motion is allowed and disposes cleanly', (
    tester,
  ) async {
    await tester.pumpWidget(host(reduceMotion: false));
    await tester.pump(const Duration(milliseconds: 700));
    expect(tester.takeException(), isNull);
    expect(tester.hasRunningAnimations, isTrue);

    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });

  testWidgets('holds still under reduced motion', (tester) async {
    await tester.pumpWidget(host(reduceMotion: true));
    await tester.pump(const Duration(milliseconds: 700));
    expect(tester.takeException(), isNull);
    expect(tester.hasRunningAnimations, isFalse);

    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });
}

class _DotScene extends CustomPainter {
  new(this.loop) : super(repaint: loop);

  final Animation<double> loop;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawCircle(
      Offset(215, 115 + worldBob(loop.value)),
      10,
      Paint()..color = const Color(0xFF000000),
    );
  }

  @override
  bool shouldRepaint(_DotScene old) => false;
}
