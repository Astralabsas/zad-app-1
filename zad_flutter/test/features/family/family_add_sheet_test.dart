// The add sheet: five kinds, one selected at a time.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/family/presentation/family_add_sheet.dart';
import 'package:zad/shared/family/domain/family.dart';

import '../../support/shell_harness.dart';

final ShellHarness _harness = ShellHarness();

void main() {
  setUpAll(_harness.open);
  testWidgets('tapping a kind chip moves the selection', (t) async {
    t.view.physicalSize = const Size(800, 1600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      UncontrolledProviderScope(
        container: _harness.container('user-1'),
        child: MaterialApp(
          theme: ZadTheme.light(),
          locale: const Locale('ar'),
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          home: Consumer(
            builder: (context, ref, _) => Scaffold(
              body: TextButton(
                onPressed: () => showFamilyAddSheet(
                  context,
                  ref,
                  const Family(id: 'f', inviteCode: 'ABC', members: []),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
    Offset checkAt() => t.getCenter(find.byIcon(Icons.check_circle_rounded));
    final before = checkAt();
    await t.tap(find.byKey(const ValueKey<String>('family-kind-elder')));
    await t.pump();
    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
    expect(checkAt(), isNot(before));
    expect(
      t.getCenter(find.byKey(const ValueKey<String>('family-kind-elder'))).dx,
      closeTo(checkAt().dx, 1),
    );
  });
}
