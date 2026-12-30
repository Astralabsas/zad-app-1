// The family on the brain map (E27d): one node per person the roster gives
// (the server already hides what the viewer may not see), linked to the
// companion in a band under the areas, a tap opens the family world, and with
// no family there is no band at all.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/brain/application/knowledge_map_controller.dart';
import 'package:zad/features/brain/data/brain_week_remote.dart';
import 'package:zad/features/brain/domain/brain_week.dart';
import 'package:zad/features/brain/domain/knowledge_map.dart';
import 'package:zad/features/brain/presentation/brain_hub_screen.dart';
import 'package:zad/features/brain/presentation/brain_map_stage.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/bank/application/bank_access_controller.dart';
import 'package:zad/shared/brain/domain/daily_brief.dart';
import 'package:zad/shared/brain/presentation/daily_brief_lines.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/worlds/application/world_views.dart';
import 'package:zad/shared/worlds/domain/family_roster.dart';
import 'package:zad/shared/worlds/presentation/roster_avatar.dart';

import '../../support/fonts.dart';
import '../../support/quiet_household.dart';

class _Map extends KnowledgeMapController {
  @override
  KnowledgeMapView build() => KnowledgeMapView(
    map: buildKnowledgeMap(
      const MapInputs(
        limit: 5000,
        committed: 1200,
        available: 3300,
        lowPantry: <MapStock>[MapStock('لبن', '1 علبة')],
      ),
    ),
    currency: 'EGP',
  );

  @override
  Future<void> refresh() async {}
}

class _Week implements BrainWeekRemote {
  @override
  Future<BrainWeek> fetch({int days = 7}) async => BrainWeek.empty;
}

RosterMember _m(String id, String name, {DateTime? seen}) => RosterMember(
  id: id,
  userId: 'u-$id',
  name: name,
  isMe: false,
  kind: 'adult',
  role: 'member',
  lastSeenAt: seen,
);

void main() {
  final now = DateTime.utc(2026, 12, 2, 12);

  Future<void> pump(WidgetTester tester, FamilyRoster? roster) async {
    tester.view
      ..physicalSize = const Size(1080, 2400)
      ..devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          adsAllowedProvider.overrideWithValue(false),
          ...quietOrbOverrides,
          bankAccessControllerProvider.overrideWith(QuietBank.new),
          dailyBriefProvider.overrideWithValue(const <BriefItem>[]),
          knowledgeMapControllerProvider.overrideWith(_Map.new),
          brainWeekRemoteProvider.overrideWithValue(_Week()),
          familyRosterProvider.overrideWith((_) async => roster),
          nowProvider.overrideWithValue(() => now),
        ],
        child: MaterialApp(
          theme: ZadTheme.light(),
          locale: const Locale('ar'),
          localizationsDelegates: ZadL10n.localizationsDelegates,
          supportedLocales: ZadL10n.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: const BrainHubScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  setUpAll(loadZadFonts);

  testWidgets('each person is a node with their name, in the band', (
    tester,
  ) async {
    await pump(
      tester,
      FamilyRoster(<RosterMember>[
        _m('a', 'بابا Ahmed', seen: now),
        _m('b', 'سارة'),
      ]),
    );
    expect(find.byKey(brainMemberKey('a')), findsOneWidget);
    expect(find.byKey(brainMemberKey('b')), findsOneWidget);
    // Faces, not letters.
    expect(
      find.descendant(
        of: find.byKey(brainMemberKey('a')),
        matching: find.byType(RosterAvatar),
      ),
      findsOneWidget,
    );
    // First name only.
    expect(find.text('بابا'), findsOneWidget);
    expect(find.text('سارة'), findsOneWidget);
    // Under the companion, not among the areas.
    final stage = tester.getRect(find.byType(BrainMapStage));
    final node = tester.getCenter(find.byKey(brainMemberKey('a')));
    expect(node.dy, greaterThan(stage.bottom - kBrainMemberBand));
    // A real touch target.
    expect(
      tester.getSize(find.byKey(brainMemberKey('a'))).height,
      greaterThanOrEqualTo(44),
    );
  });

  testWidgets('a tap on a person opens the family world', (tester) async {
    var opened = 0;
    ZadScreens.showFamilyScreen = (context, {initialTab = 0}) async {
      opened++;
    };
    await pump(tester, FamilyRoster(<RosterMember>[_m('a', 'بابا')]));
    await tester.tap(find.byKey(brainMemberKey('a')));
    await tester.pump();
    expect(opened, 1);
  });

  testWidgets('no family, no band and no nodes', (tester) async {
    await pump(tester, null);
    expect(find.byType(BrainMapStage), findsOneWidget);
    expect(find.byKey(brainMemberKey('a')), findsNothing);
    final stage = tester.getRect(find.byType(BrainMapStage));
    expect(stage.height, lessThan(540));
  });
}
