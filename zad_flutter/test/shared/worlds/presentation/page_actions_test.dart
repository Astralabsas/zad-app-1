import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/shared/worlds/presentation/page_actions.dart';

void main() {
  Future<List<String>> tapAll(
    WidgetTester tester,
    List<(String, Finder)> taps,
  ) async {
    final calls = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: ZadTheme.light(),
        locale: const Locale('ar'),
        localizationsDelegates: ZadL10n.localizationsDelegates,
        supportedLocales: ZadL10n.supportedLocales,
        home: Scaffold(
          body: ZadPageActions(
            photo: (
              label: 'photo',
              hint: null,
              onTap: () => calls.add('photo'),
            ),
            add: (label: 'add', hint: null, onTap: () => calls.add('add')),
            onTalk: () => calls.add('talk'),
          ),
        ),
      ),
    );
    for (final (name, finder) in taps) {
      await tester.tap(finder);
      await tester.pump();
      expect(calls.last, name);
    }
    return calls;
  }

  testWidgets('the docked camera button runs the page photo action', (
    tester,
  ) async {
    final calls = await tapAll(tester, [
      ('photo', find.byKey(const ValueKey<String>('page-camera'))),
    ]);
    expect(calls, ['photo']);
  });

  testWidgets('the docked voice button runs the talk action', (tester) async {
    final calls = await tapAll(tester, [
      ('talk', find.byKey(const ValueKey<String>('page-voice'))),
    ]);
    expect(calls, ['talk']);
  });

  testWidgets('the docked add button runs the page add action', (tester) async {
    final calls = await tapAll(tester, [
      ('add', find.byKey(const ValueKey<String>('page-add'))),
    ]);
    expect(calls, ['add']);
  });
}
