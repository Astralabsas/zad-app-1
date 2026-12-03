// A pushed world page starts below the phone's status bar (emulator,
// 2026-12-03: the back arrow sat under the clock).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/companion/application/companion_controller.dart';
import 'package:zad/shared/worlds/world_scaffold.dart';
import 'package:zad/shared/worlds/zad_world.dart';

void main() {
  testWidgets('the back arrow is below the status bar', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [companionLookProvider.overrideWithValue(null)],
        child: MaterialApp(
          theme: ZadTheme.light(),
          locale: const Locale('ar'),
          supportedLocales: const <Locale>[Locale('ar')],
          localizationsDelegates: ZadL10n.localizationsDelegates,
          home: const MediaQuery(
            data: MediaQueryData(padding: EdgeInsets.only(top: 40)),
            child: Scaffold(
              body: ZadWorldScaffold(
                world: ZadWorld.brain,
                title: 'عنوان',
                showBack: true,
                stage: SizedBox(height: 10),
                slivers: <Widget>[],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(
      tester.getRect(find.byType(IconButton).first).top,
      greaterThanOrEqualTo(40),
    );
    await tester.pumpWidget(const SizedBox());
  });
}
