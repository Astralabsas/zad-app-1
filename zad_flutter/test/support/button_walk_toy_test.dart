// Tries the button walk (button_walk.dart) on a toy app: a dead button, a
// button that throws, one that opens a sheet, one that pushes a page, a
// delete button that must never be pressed, and a switch row.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'button_walk.dart';

void main() {
  testWidgets('presses the safe buttons and never the denied ones', (
    tester,
  ) async {
    var deleted = 0;
    var switched = 0;
    var ticked = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: ListView(
              children: <Widget>[
                TextButton(onPressed: () {}, child: const Text('ميت')),
                StatefulBuilder(
                  builder: (_, setState) => ListTile(
                    title: const Text('علامة'),
                    trailing: ticked ? const Icon(Icons.check) : null,
                    onTap: () => setState(() => ticked = true),
                  ),
                ),
                ChoiceChip(
                  label: const Text('مختار'),
                  selected: true,
                  onSelected: (_) {},
                ),
                TextButton(
                  onPressed: () => throw StateError('boom'),
                  child: const Text('بيرمي'),
                ),
                TextButton(
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    builder: (_) => const SizedBox(
                      height: 200,
                      child: Center(child: Text('ورقة')),
                    ),
                  ),
                  child: const Text('ورقة'),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).push<void>(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          const Scaffold(body: Center(child: Text('صفحة'))),
                    ),
                  ),
                  child: const Text('صفحة'),
                ),
                TextButton(
                  onPressed: () => deleted++,
                  child: const Text('احذف'),
                ),
                ListTile(
                  title: const Text('تنبيهات'),
                  trailing: Switch(value: false, onChanged: (_) => switched++),
                  onTap: () => switched++,
                ),
                for (var i = 0; i < 30; i++) Text('سطر $i'),
                TextButton(
                  onPressed: () => deleted++,
                  child: const Text('Send now'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final lines = <String>[];
    final walk = ButtonWalk(
      tester,
      (name) async {},
      lines.add,
      settleFrames: 2,
    );
    await walk.run(<ButtonScreen>[ButtonScreen('toy', () {})]);

    String status(String label) => walk.rows
        .firstWhere(
          (r) => r.label == label,
          orElse: () => const ButtonRow('NONE', '', '', ''),
        )
        .status;
    expect(status('ميت'), 'DEAD');
    expect(status('مختار'), 'OK');
    expect(status('علامة'), 'OK');
    expect(status('بيرمي'), 'ERROR');
    expect(status('ورقة'), 'OK');
    expect(status('صفحة'), 'OK');
    expect(status('احذف'), 'SKIPPED');
    expect(status('تنبيهات'), 'SKIPPED');
    expect(status('Send now'), 'SKIPPED');
    expect(deleted, 0);
    expect(switched, 0);
    expect(lines.last, startsWith('ZADBUTTON|TOTAL'));
  });

  testWidgets('returns to shell between pushed screens and respects limits', (
    tester,
  ) async {
    final navKey = GlobalKey<NavigatorState>();
    BuildContext rootCtx() => navKey.currentContext!;
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navKey,
        home: const Scaffold(body: Center(child: Text('shell'))),
      ),
    );
    final lines = <String>[];
    final walk = ButtonWalk(
      tester,
      (name) async {},
      lines.add,
      settleFrames: 2,
      maxScreenDuration: const Duration(seconds: 15),
    );

    void pushPage(String title) {
      Navigator.of(rootCtx()).push<void>(
        MaterialPageRoute<void>(
          builder: (c) => Scaffold(
            body: Column(
              children: <Widget>[
                Text(title),
                TextButton(
                  onPressed: () => Navigator.of(c).popUntil((r) => r.isFirst),
                  child: const Text('تبديل'),
                ),
                TextButton(onPressed: () {}, child: const Text('زرار')),
              ],
            ),
          ),
        ),
      );
    }

    await walk.run(<ButtonScreen>[
      ButtonScreen('first', () => pushPage('first')),
      ButtonScreen('second', () => pushPage('second')),
    ]);

    expect(
      walk.rows.where((r) => r.status == 'ERROR'),
      isEmpty,
      reason: lines.join('\n'),
    );
    expect(
      walk.rows.any((r) => r.screen == 'second' && r.label == 'زرار'),
      isTrue,
    );
  });
}
