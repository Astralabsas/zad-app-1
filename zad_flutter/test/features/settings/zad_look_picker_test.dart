/// Tests for [ZadLookPicker].
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_look.dart';
import 'package:zad/features/settings/presentation/zad_look_picker.dart';

void main() {
  testWidgets('renders 3 tiles', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ZadLookPicker(
            selected: ZadLook.luxe,
            onChanged: (_) {},
            label: (look) => look.name,
          ),
        ),
      ),
    );

    for (final look in ZadLook.values) {
      expect(find.byKey(ValueKey('look-${look.name}')), findsOneWidget);
    }
  });

  testWidgets('tapping look-calm calls onChanged with ZadLook.calm', (
    tester,
  ) async {
    ZadLook? selectedLook;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ZadLookPicker(
            selected: ZadLook.luxe,
            onChanged: (look) => selectedLook = look,
            label: (look) => look.name,
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('look-calm')));
    expect(selectedLook, ZadLook.calm);
  });

  testWidgets('selected tile shows Icons.check', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ZadLookPicker(
            selected: ZadLook.luxe,
            onChanged: (_) {},
            label: (look) => look.name,
          ),
        ),
      ),
    );

    expect(find.byIcon(Icons.check), findsOneWidget);
  });
}
