// The home family strip: a tap on a member opens the family tab.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/home/presentation/home_family_strip.dart';
import 'package:zad/shared/navigation/shell_navigation.dart';
import 'package:zad/shared/worlds/application/world_views.dart';
import 'package:zad/shared/worlds/domain/family_roster.dart';

import '../../support/quiet_household.dart';

void main() {
  testWidgets('a tap on a family member opens the family tab', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...quietOrbOverrides,
          familyRosterProvider.overrideWith(
            (ref) async => const FamilyRoster(<RosterMember>[
              RosterMember(
                id: 'a',
                userId: 'u',
                name: 'أمي',
                isMe: true,
                kind: 'adult',
                role: 'admin',
              ),
              RosterMember(
                id: 'b',
                userId: 'u2',
                name: 'ياسين',
                isMe: false,
                kind: 'child',
                role: 'member',
              ),
            ]),
          ),
        ],
        child: const MaterialApp(
          locale: Locale('ar'),
          localizationsDelegates: ZadL10n.localizationsDelegates,
          supportedLocales: ZadL10n.supportedLocales,
          home: Scaffold(
            body: SingleChildScrollView(child: HomeFamilyStrip()),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(HomeFamilyStrip)),
    );
    expect(container.read(shellNavigationProvider), isNull);

    await tester.tap(find.text('ياسين').first);
    await tester.pump();
    expect(container.read(shellNavigationProvider), ShellTab.family);
  });
}
