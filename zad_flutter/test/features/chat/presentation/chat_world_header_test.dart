import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/chat/presentation/chat_world_header.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/orb/domain/companion_state.dart';

import '../../../support/quiet_household.dart';

void main() {
  late ZadL10n l;
  setUpAll(() async => l = await ZadL10n.delegate.load(const Locale('ar')));

  const title = 'عنوان العالم';

  ChatWorldHeader header({required bool showClear, VoidCallback? onClear}) =>
      ChatWorldHeader(
        title: title,
        eyebrow: 'زاد',
        stateLine: 'جاهز',
        pose: CompanionState.idle,
        collapsed: true,
        showClear: showClear,
        onClear: onClear ?? () {},
      );

  // Reduced motion stops the scene's loop, so pumpAndSettle can finish.
  Widget app(Widget home) => ProviderScope(
    overrides: quietOrbOverrides,
    child: MaterialApp(
      locale: const Locale('ar'),
      localizationsDelegates: ZadL10n.localizationsDelegates,
      supportedLocales: ZadL10n.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true),
        child: child!,
      ),
      home: home,
    ),
  );

  testWidgets('the brain button opens the brain hub', (tester) async {
    final opened = <String>[];
    ZadScreens.showBrainHub = (_) async => opened.add('brain');
    await tester.pumpWidget(app(Scaffold(body: header(showClear: false))));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(l.drawerBrain));
    await tester.pumpAndSettle();
    expect(opened, <String>['brain']);
  });

  testWidgets('the new-conversation button asks to clear the chat', (
    tester,
  ) async {
    var cleared = 0;
    await tester.pumpWidget(
      app(Scaffold(body: header(showClear: true, onClear: () => cleared++))),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(l.chatNewTooltip));
    await tester.pumpAndSettle();
    expect(cleared, 1);
  });

  testWidgets('the back button leaves the world it was opened in', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(
        Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    builder: (_) => Scaffold(body: header(showClear: false)),
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text(title), findsOneWidget);
    await tester.tap(find.byTooltip(l.worldBack));
    await tester.pumpAndSettle();
    expect(find.text(title), findsNothing);
    expect(find.text('open'), findsOneWidget);
  });
}
