import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/home/presentation/simple_home.dart';
import 'package:zad/shared/home_mode/home_mode.dart';

void main() {
  testWidgets('one card, no text input, a tap opens the voice', (tester) async {
    var opened = 0;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: ZadTheme.light(),
          locale: const Locale('ar'),
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          home: Scaffold(
            body: SimpleHome(onOpenVoice: () => opened++, name: 'جدو'),
          ),
        ),
      ),
    );
    expect(find.byType(TextField), findsNothing);
    expect(find.byType(TextFormField), findsNothing);
    expect(find.byType(InkWell), findsOneWidget);
    expect(find.text('جدو'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('simple-home-card')));
    expect(opened, 1);
  });

  testWidgets('renders mode switcher and lets user exit Simple mode in 1 tap', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(412, 915));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final picked = <HomeMode>[];
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: ZadTheme.light(),
          locale: const Locale('ar'),
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          home: Scaffold(
            body: SimpleHome(
              onOpenVoice: () {},
              name: 'أحمد',
              mode: HomeMode.simple,
              onModeChanged: picked.add,
              glance: const SizedBox(
                key: ValueKey<String>('test-glance'),
                height: 60,
              ),
              actions: <SimpleAction>[
                for (var i = 0; i < 4; i++)
                  SimpleAction(
                    icon: Icons.star,
                    label: 'قسم $i',
                    onTap: (_) async {},
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(
      find.byKey(const ValueKey<String>('home-mode-switcher')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey<String>('test-glance')), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey<String>('home-mode-pill-smart')),
    );
    expect(picked, <HomeMode>[HomeMode.smart]);

    await tester.tap(
      find.byKey(const ValueKey<String>('home-mode-pill-current')),
    );
    expect(picked, <HomeMode>[HomeMode.smart, HomeMode.current]);
  });
}
