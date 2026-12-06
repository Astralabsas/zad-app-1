// Owner 2026-12-06: a light wait ad while two family AI requests load: the
// @Zad chat answer (`family_assistant`) and the goal suggestion
// (`family_goals_suggest`). It shows only when ads are allowed (not kids mode,
// not a paid plan) and never opens a full-screen ad. The chore plan has no
// loading area (the sheet opens once the plan is back), so it has none.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/family/presentation/family_chat_tab.dart';
import 'package:zad/features/family/presentation/family_tabs.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/ads/presentation/ai_wait_ad.dart';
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
  new(this.initial);
  final FamilyLifeView initial;
  @override
  FamilyLifeView build() => initial;
  @override
  Future<void> refresh() async {}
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

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('zad_family_wait_ad');
    Hive.init(dir.path);
    store = await ZadLocalStore.open();
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    await dir.delete(recursive: true);
  });

  final me = _member('m1', FamilyRole.admin);
  final family = Family(
    id: 'f1',
    inviteCode: 'ZAD-1A2B3C4D5E',
    members: <FamilyMember>[me, _member('m2', FamilyRole.child)],
  );

  Future<void> pump(
    WidgetTester tester, {
    required FamilyLifeView view,
    required bool allowed,
    required Widget body,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...quietOrbOverrides,
          adsAllowedProvider.overrideWithValue(allowed),
          familyControllerProvider.overrideWith(() => _Family(family)),
          familyLifeControllerProvider.overrideWith(() => _Life(view)),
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
          home: Scaffold(body: body),
        ),
      ),
    );
    await tester.pump();
  }

  const msgs = <FamilyMessage>[
    FamilyMessage(
      id: 'x1',
      senderId: 'm2',
      message: 'مرحبا',
      type: FamilyMessageType.text,
    ),
  ];

  Widget chat() => FamilyChatTab(family: family, me: me);
  Widget goals() => CustomScrollView(
    slivers: <Widget>[FamilyGoalsTab(family: family)],
  );

  testWidgets('@Zad answering: the wait ad is in the chat when allowed', (
    tester,
  ) async {
    await pump(
      tester,
      view: const FamilyLifeView(
        isLoading: false,
        messages: msgs,
        isZadThinking: true,
      ),
      allowed: true,
      body: chat(),
    );
    expect(find.byType(ZadAiWaitAd), findsOneWidget);
    await tester.pump(ZadAiWaitAd.nativeAfter);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('@Zad answering: no wait ad when ads are not allowed', (
    tester,
  ) async {
    await pump(
      tester,
      view: const FamilyLifeView(
        isLoading: false,
        messages: msgs,
        isZadThinking: true,
      ),
      allowed: false,
      body: chat(),
    );
    await tester.pump(const Duration(seconds: 5));
    expect(tester.getSize(find.byType(ZadAiWaitAd)).height, 0);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('no wait ad in the chat when @Zad is not answering', (
    tester,
  ) async {
    await pump(
      tester,
      view: const FamilyLifeView(isLoading: false, messages: msgs),
      allowed: true,
      body: chat(),
    );
    expect(find.byType(ZadAiWaitAd), findsNothing);
  });

  testWidgets('goal suggestion loading: wait ad when allowed', (tester) async {
    await pump(
      tester,
      view: const FamilyLifeView(isLoading: false, isSuggesting: true),
      allowed: true,
      body: goals(),
    );
    expect(find.byType(ZadAiWaitAd), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('goal suggestion loading: none when ads are not allowed', (
    tester,
  ) async {
    await pump(
      tester,
      view: const FamilyLifeView(isLoading: false, isSuggesting: true),
      allowed: false,
      body: goals(),
    );
    await tester.pump(const Duration(seconds: 5));
    expect(tester.getSize(find.byType(ZadAiWaitAd)).height, 0);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('goal suggestion idle: no wait ad', (tester) async {
    await pump(
      tester,
      view: const FamilyLifeView(isLoading: false),
      allowed: true,
      body: goals(),
    );
    expect(find.byType(ZadAiWaitAd), findsNothing);
  });
}
