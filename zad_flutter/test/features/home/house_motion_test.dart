// The house's decorative motion: it moves when seen, and holds still with
// motion off, in a hidden tab and once scrolled away.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/components/zad_idle_motion.dart';
import 'package:zad/features/home/presentation/house_scene.dart';

import '../../support/shell_harness.dart';

void main() {
  final harness = ShellHarness();
  setUp(harness.open);
  setUp(() => ZadIdleMotion.loops = true);
  tearDown(() => ZadIdleMotion.loops = false);

  final jar = find.byKey(
    const ValueKey<String>('house-fridge-2'),
    skipOffstage: false,
  );
  double shift(WidgetTester tester) => tester
      .widget<Transform>(
        find.descendant(
          of: jar,
          matching: find.byType(Transform, skipOffstage: false),
          skipOffstage: false,
        ),
      )
      .transform
      .getTranslation()
      .y;

  Widget house() => HouseScene(
    rooms: const <HouseRoom>[],
    sky: HouseSky.day,
    askLabel: 'ask',
    onAsk: () {},
    fridge: 4,
  );

  Future<void> pump(
    WidgetTester tester,
    Widget body, {
    bool still = false,
  }) async {
    await tester.binding.setSurfaceSize(const Size(400, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final container = harness.container('user-1');
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              size: const Size(400, 800),
              disableAnimations: still,
            ),
            child: Scaffold(body: body),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 1600));
  }

  testWidgets('a seen house sways', (tester) async {
    await pump(tester, SingleChildScrollView(child: house()));
    expect(shift(tester), isNot(0));
  });

  testWidgets('motion off: it sits as drawn', (tester) async {
    await pump(tester, SingleChildScrollView(child: house()), still: true);
    expect(shift(tester), 0);
  });

  testWidgets('a hidden tab does not animate', (tester) async {
    await pump(
      tester,
      IndexedStack(
        index: 1,
        children: <Widget>[
          SingleChildScrollView(child: house()),
          const SizedBox.shrink(),
        ],
      ),
    );
    expect(shift(tester), 0);
  });

  testWidgets('scrolled away it stops, and starts again', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await pump(
      tester,
      SingleChildScrollView(
        controller: scroll,
        child: Column(
          children: <Widget>[house(), const SizedBox(height: 2000)],
        ),
      ),
    );
    scroll.jumpTo(1200);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(shift(tester), 0);
    scroll.jumpTo(0);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1600));
    expect(shift(tester), isNot(0));
  });
}
