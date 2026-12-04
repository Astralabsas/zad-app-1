import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/home/presentation/simple_home.dart';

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
}
