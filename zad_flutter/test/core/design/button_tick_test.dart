import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';

void main() {
  testWidgets('every live button ticks once, a disabled one does not', (
    tester,
  ) async {
    final ticks = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') ticks.add(call.arguments);
        return null;
      },
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: ZadTheme.light(),
        home: Scaffold(
          body: Column(
            children: <Widget>[
              FilledButton(onPressed: () {}, child: const Text('a')),
              IconButton(onPressed: () {}, icon: const Icon(Icons.add)),
              ListTile(onTap: () {}, title: const Text('b')),
              const TextButton(onPressed: null, child: Text('off')),
            ],
          ),
        ),
      ),
    );
    for (final target in <Finder>[
      find.text('a'),
      find.byIcon(Icons.add),
      find.text('b'),
      find.text('off'),
    ]) {
      await tester.tap(target);
      await tester.pumpAndSettle();
    }
    expect(ticks, List<String>.filled(3, 'HapticFeedbackType.selectionClick'));
  });
}
