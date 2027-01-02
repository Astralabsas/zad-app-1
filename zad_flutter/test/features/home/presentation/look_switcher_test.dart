import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_look.dart';
import 'package:zad/core/design/zad_look_setting.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/home/presentation/look_switcher.dart';

void main() {
  testWidgets('each look pill picks that look', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          locale: Locale('ar'),
          localizationsDelegates: ZadL10n.localizationsDelegates,
          supportedLocales: ZadL10n.supportedLocales,
          home: Scaffold(body: ZadLookSwitcher()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    for (final look in ZadLook.values) {
      await tester.tap(find.byKey(ValueKey<String>('top-look-${look.name}')));
      await tester.pumpAndSettle();
      expect(container.read(zadLookProvider), look);
    }
  });
}
