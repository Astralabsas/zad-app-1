import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/components/zad_anim_icon.dart';
import 'package:zad/core/design/components/zad_idle_motion.dart';

void main() {
  Widget host(Widget child, {bool noMotion = false}) => MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: noMotion),
      child: Scaffold(body: Center(child: child)),
    ),
  );

  testWidgets('every kind renders without overflow', (tester) async {
    await tester.pumpWidget(
      host(
        Wrap(
          children: [
            for (final k in ZadAnimKind.values) ZadAnimIcon(k, size: 40),
          ],
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.byType(ZadAnimIcon), findsNWidgets(ZadAnimKind.values.length));
  });

  testWidgets('static when animations are disabled', (tester) async {
    final was = ZadIdleMotion.loops;
    ZadIdleMotion.loops = true;
    addTearDown(() => ZadIdleMotion.loops = was);
    await tester.pumpWidget(
      host(const ZadAnimIcon(ZadAnimKind.fire), noMotion: true),
    );
    await tester.pumpAndSettle();
    expect(tester.hasRunningAnimations, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('loops when motion is allowed and stops when removed', (
    tester,
  ) async {
    final was = ZadIdleMotion.loops;
    ZadIdleMotion.loops = true;
    addTearDown(() => ZadIdleMotion.loops = was);
    await tester.pumpWidget(host(const ZadAnimIcon(ZadAnimKind.heart)));
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpWidget(host(const SizedBox()));
    expect(tester.hasRunningAnimations, isFalse);
  });
}
