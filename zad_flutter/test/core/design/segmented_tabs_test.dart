// The chosen tab of a strip wider than the phone is on screen, and bringing
// it there does not move the page under it.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/components/zad_kotlin_surfaces.dart';

void main() {
  testWidgets('the chosen tab is on screen, the page stays put', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(320, 640)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const tabs = <String>[
      'Everything',
      'Subscriptions',
      'Bills to pay',
      'Instalments',
      'Loans and rent',
    ];
    final page = ScrollController();
    addTearDown(page.dispose);
    Future<void> show(int chosen) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListView(
              controller: page,
              children: <Widget>[
                const SizedBox(height: 500),
                ZadSegmentedTabs(
                  tabs: tabs,
                  selectedIndex: chosen,
                  onSelect: (_) {},
                ),
                const SizedBox(height: 2000),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
    }

    for (final chosen in <int>[4, 0, 3]) {
      await show(chosen);
      final at = tester.getRect(find.text(tabs[chosen]));
      expect(at.left, greaterThanOrEqualTo(0), reason: tabs[chosen]);
      expect(at.right, lessThanOrEqualTo(320), reason: tabs[chosen]);
      expect(page.offset, 0);
    }
  });
}
