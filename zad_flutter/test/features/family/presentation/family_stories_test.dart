import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/family/presentation/family_stories.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/data/family_repository.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/worlds/application/world_views.dart';

import '../../../support/quiet_household.dart';

class _Family extends QuietFamily {
  new(this.view);

  final FamilyView view;

  @override
  FamilyView build() => view;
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

  Future<({List<String> opened, List<int> adds})> pump(
    WidgetTester tester,
  ) async {
    final opened = <String>[];
    final adds = <int>[];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          familyControllerProvider.overrideWith(
            () => _Family(
              const FamilyView(status: InFamily(family), userId: 'u1'),
            ),
          ),
          familyRosterProvider.overrideWith((ref) async => null),
          ...quietOrbOverrides,
        ],
        child: MaterialApp(
          locale: const Locale('ar'),
          localizationsDelegates: ZadL10n.localizationsDelegates,
          supportedLocales: ZadL10n.supportedLocales,
          home: Scaffold(
            body: FamilyStories(
              family: family,
              onOpen: (m) => opened.add(m.id),
              onAdd: () => adds.add(1),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return (opened: opened, adds: adds);
  }

  testWidgets('tapping a member story opens that member', (tester) async {
    final r = await pump(tester);
    await tester.tap(find.text('Sara'));
    await tester.pumpAndSettle();
    expect(r.opened, <String>['m2']);
  });

  testWidgets('the plus story opens the add sheet', (tester) async {
    final r = await pump(tester);
    await tester.tap(find.text(l.familyAddLabel));
    await tester.pumpAndSettle();
    expect(r.adds, <int>[1]);
    expect(r.opened, isEmpty);
  });
}
