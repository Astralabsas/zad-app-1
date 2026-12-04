import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/components/zad_scene.dart';

void main() {
  Future<void> pump(
    WidgetTester tester,
    ZadScene scene, {
    bool reduced = false,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: reduced),
          child: Scaffold(body: Center(child: scene)),
        ),
      ),
    );
  }

  double opacity(WidgetTester tester) => tester
      .widget<Opacity>(
        find
            .ancestor(of: find.text('art'), matching: find.byType(Opacity))
            .first,
      )
      .opacity;

  testWidgets('entry: starts hidden, ends shown', (tester) async {
    await pump(tester, const ZadScene(child: Text('art')));
    expect(opacity(tester), lessThan(0.1));
    await tester.pumpAndSettle();
    expect(opacity(tester), 1);
  });

  testWidgets('reduced motion: shown at once', (tester) async {
    await pump(tester, const ZadScene(child: Text('art')), reduced: true);
    expect(opacity(tester), 1);
  });

  testWidgets('onPoke: touch and drag report the point', (tester) async {
    final points = <Offset>[];
    await pump(tester, ZadScene(onPoke: points.add, child: const Text('art')));
    await tester.pumpAndSettle();
    final g = await tester.startGesture(tester.getCenter(find.text('art')));
    await g.moveBy(const Offset(10, 0));
    await g.up();
    expect(points.length, greaterThanOrEqualTo(2));
  });

  testWidgets('moment slot: drawn with the line, absent when it is null', (
    tester,
  ) async {
    Widget moment(BuildContext c, String line) => Text('moment:$line');
    var asked = 0;
    await pump(
      tester,
      ZadScene(
        momentLine: () {
          asked++;
          return 'hello';
        },
        momentBuilder: moment,
        child: const Text('art'),
      ),
    );
    expect(find.text('moment:hello'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(asked, 1);
    await pump(
      tester,
      ZadScene(
        key: UniqueKey(),
        momentLine: () => null,
        momentBuilder: moment,
        child: const Text('art'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('moment:'), findsNothing);
  });

  testWidgets('adSlot: rendered only when allowed and not in gameplay', (
    tester,
  ) async {
    const ad = Text('the-ad');
    await pump(
      tester,
      ZadScene(
        key: UniqueKey(),
        adSlot: ad,
        adAllowed: true,
        child: const Text('art'),
      ),
    );
    expect(find.text('the-ad'), findsOneWidget);
    await pump(
      tester,
      ZadScene(key: UniqueKey(), adSlot: ad, child: const Text('art')),
    );
    expect(find.text('the-ad'), findsNothing);
    await pump(
      tester,
      ZadScene(
        key: UniqueKey(),
        adSlot: ad,
        adAllowed: true,
        gameplay: true,
        child: const Text('art'),
      ),
    );
    expect(find.text('the-ad'), findsNothing);
  });
}
