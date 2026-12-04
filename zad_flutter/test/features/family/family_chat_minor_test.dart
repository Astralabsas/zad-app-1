// The family chat's rule for a child: a plain message goes, but no pinning,
// no poll, and no message past 1000 characters (the server refuses them too —
// 20261129130000_minor_chat_rules).

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/family/presentation/family_chat_tab.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/application/family_life_controller.dart';
import 'package:zad/shared/family/data/family_repository.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/family/domain/family_life.dart';

import '../../support/quiet_household.dart';

class _Family extends FamilyController {
  new(this.family);
  final Family family;
  @override
  FamilyView build() => FamilyView(status: InFamily(family), userId: 'me');
  @override
  Future<void> refresh() async {}
}

class _Life extends FamilyLifeController {
  final List<String> sent = <String>[];

  @override
  FamilyLifeView build() => const FamilyLifeView(
    isLoading: false,
    messages: <FamilyMessage>[
      FamilyMessage(
        id: 'x1',
        senderId: 'm2',
        message: 'مرحبا',
        type: FamilyMessageType.text,
      ),
    ],
  );

  @override
  Future<void> refresh() async {}

  @override
  Future<bool> send(
    String text, {
    FamilyMessageType type = FamilyMessageType.text,
    String? metadata,
  }) async {
    sent.add(text);
    return true;
  }
}

FamilyMember _member(String id, FamilyRole role) => FamilyMember(
  id: id,
  userId: id == 'm1' ? 'me' : 'u$id',
  role: role,
  alias: id,
);

void main() {
  late Directory dir;
  late ZadLocalStore store;
  late _Life life;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('zad_minor_chat');
    Hive.init(dir.path);
    store = await ZadLocalStore.open();
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    await dir.delete(recursive: true);
  });

  Future<void> pump(WidgetTester tester, FamilyRole role) async {
    final me = _member('m1', role);
    final family = Family(
      id: 'f1',
      inviteCode: 'ZAD-1A2B3C4D5E',
      members: <FamilyMember>[me, _member('m2', FamilyRole.admin)],
    );
    life = _Life();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...quietOrbOverrides,
          familyControllerProvider.overrideWith(() => _Family(family)),
          familyLifeControllerProvider.overrideWith(() => life),
          supabaseClientProvider.overrideWithValue(quietSupabase),
          localStoreProvider.overrideWithValue(store),
        ],
        child: MaterialApp(
          theme: ZadTheme.light(),
          locale: const Locale('ar'),
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: Scaffold(
            body: FamilyChatTab(family: family, me: me),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openTools(WidgetTester tester) async {
    await tester.tap(find.byIcon(ZadIcons.add));
    await tester.pumpAndSettle();
  }

  testWidgets('a child sends a plain message', (tester) async {
    await pump(tester, FamilyRole.child);
    await tester.enterText(find.byType(TextField), 'أنا رجعت من المدرسة');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pumpAndSettle();
    expect(life.sent, <String>['أنا رجعت من المدرسة']);
  });

  testWidgets('a child cannot pin a message or start a poll', (tester) async {
    await pump(tester, FamilyRole.child);
    expect(find.byTooltip('تثبيت'), findsNothing);
    await openTools(tester);
    expect(find.byIcon(ZadIcons.poll), findsNothing);
    expect(find.byIcon(ZadIcons.sos), findsOneWidget, reason: 'SOS stays');
  });

  testWidgets('a child cannot type past 1000 characters', (tester) async {
    await pump(tester, FamilyRole.child);
    await tester.enterText(find.byType(TextField), 'ا' * 1200);
    await tester.pump();
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text.length, kMinorMessageLimit);
  });

  testWidgets('an adult can still pin, poll and write long', (tester) async {
    await pump(tester, FamilyRole.member);
    expect(find.byTooltip('تثبيت'), findsWidgets);
    await openTools(tester);
    expect(find.byIcon(ZadIcons.poll), findsOneWidget);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'ا' * 1200);
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text.length, 1200);
  });
}
