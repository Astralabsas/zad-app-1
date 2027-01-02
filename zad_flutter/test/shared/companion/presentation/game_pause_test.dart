import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/shared/companion/presentation/game_pause.dart';

void main() {
  late ZadL10n l;
  setUpAll(() async => l = await ZadL10n.delegate.load(const Locale('ar')));

  testWidgets('the resume button calls onResume once', (tester) async {
    var resumes = 0;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        localizationsDelegates: ZadL10n.localizationsDelegates,
        supportedLocales: ZadL10n.supportedLocales,
        home: Scaffold(body: GamePauseOverlay(onResume: () => resumes++)),
      ),
    );
    expect(find.text(l.gamePaused), findsOneWidget);
    await tester.tap(find.text(l.gameResume));
    await tester.pump();
    expect(resumes, 1);
  });
}
