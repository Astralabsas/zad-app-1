import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/tasbiha/presentation/tasbiha_dock.dart';

void main() {
  late int taps;
  late int resets;
  late List<int> cycles;

  Future<void> pump(WidgetTester tester) async {
    taps = 0;
    resets = 0;
    cycles = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: ZadTheme.light(),
        locale: const Locale('ar'),
        localizationsDelegates: ZadL10n.localizationsDelegates,
        supportedLocales: ZadL10n.supportedLocales,
        home: Scaffold(
          body: Stack(
            children: <Widget>[
              TasbihaDock(
                score: 7,
                cycle: 33,
                message: null,
                onTap: () => taps++,
                onReset: () => resets++,
                onCycle: cycles.add,
              ),
            ],
          ),
        ),
      ),
    );
  }

  testWidgets('the bead counts one tap', (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(const ValueKey<String>('tasbiha-bead')));
    await tester.pump();
    expect(taps, 1);
    expect(resets, 0);
  });

  testWidgets('the reset button calls reset and nothing else', (tester) async {
    await pump(tester);
    await tester.tap(find.byIcon(Icons.refresh_rounded));
    await tester.pump();
    expect(resets, 1);
    expect(taps, 0);
  });

  testWidgets('each cycle chip reports its own length', (tester) async {
    await pump(tester);
    await tester.tap(find.text('33'));
    await tester.pump();
    await tester.tap(find.text('100'));
    await tester.pump();
    expect(cycles, [33, 100]);
    expect(taps, 0);
  });
}
