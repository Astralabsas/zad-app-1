import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/family/presentation/family_send_sheet.dart';
import 'package:zad/shared/family/application/family_life_controller.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/family/domain/family_life.dart';

class _Life extends FamilyLifeController {
  new({required this.sent, required this.accept});

  final List<String> sent;
  final bool accept;

  @override
  FamilyLifeView build() => const FamilyLifeView();

  @override
  Future<bool> send(
    String text, {
    FamilyMessageType type = FamilyMessageType.text,
    String? metadata,
  }) async {
    sent.add(text);
    return accept;
  }
}

void main() {
  late ZadL10n l;
  setUpAll(() async => l = await ZadL10n.delegate.load(const Locale('ar')));

  const me = FamilyMember(
    id: 'm1',
    userId: 'u1',
    role: FamilyRole.admin,
    alias: 'Me',
  );
  const other = FamilyMember(
    id: 'm2',
    userId: 'u2',
    role: FamilyRole.member,
    alias: 'Sara',
  );
  const family = Family(
    id: 'f1',
    inviteCode: 'ABC',
    members: <FamilyMember>[me, other],
  );

  // Opens the sheet from a button, so a sent message can close it.
  Future<List<String>> pump(WidgetTester tester, {bool accept = true}) async {
    final sent = <String>[];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          familyLifeControllerProvider.overrideWith(
            () => _Life(sent: sent, accept: accept),
          ),
        ],
        child: MaterialApp(
          locale: const Locale('ar'),
          localizationsDelegates: ZadL10n.localizationsDelegates,
          supportedLocales: ZadL10n.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () =>
                      showFamilySendSheet(context, family: family, me: me),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('send-text')), findsOneWidget);
    return sent;
  }

  bool chipSelected(WidgetTester tester, String key) =>
      tester.widget<FilterChip>(find.byKey(ValueKey<String>(key))).selected;

  testWidgets('choosing everyone clears the one member picked before', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.byKey(const ValueKey<String>('send-to-m2')));
    await tester.pumpAndSettle();
    expect(chipSelected(tester, 'send-to-m2'), isTrue);
    await tester.tap(find.byKey(const ValueKey<String>('send-to-all')));
    await tester.pumpAndSettle();
    expect(chipSelected(tester, 'send-to-m2'), isFalse);
  });

  testWidgets('a message to one member starts with their name and is sent', (
    tester,
  ) async {
    final sent = await pump(tester);
    await tester.tap(find.byKey(const ValueKey<String>('send-to-m2')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey<String>('send-text')),
      'مرحبا',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey<String>('send-go')));
    await tester.pumpAndSettle();
    expect(sent, <String>['@Sara مرحبا']);
    expect(find.byKey(const ValueKey<String>('send-text')), findsNothing);
    expect(find.text(l.familySendDone), findsOneWidget);
  });

  testWidgets('a message to everyone is sent without names', (tester) async {
    final sent = await pump(tester);
    await tester.enterText(
      find.byKey(const ValueKey<String>('send-text')),
      'مرحبا',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey<String>('send-go')));
    await tester.pumpAndSettle();
    expect(sent, <String>['مرحبا']);
  });

  testWidgets('a refused send keeps the text and says it did not go', (
    tester,
  ) async {
    await pump(tester, accept: false);
    await tester.enterText(
      find.byKey(const ValueKey<String>('send-text')),
      'مرحبا',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey<String>('send-go')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('send-failed')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('send-text')), findsOneWidget);
    expect(find.text('مرحبا'), findsOneWidget);
  });
}
