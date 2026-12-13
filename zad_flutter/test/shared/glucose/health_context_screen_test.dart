// E33 7.4: the member declares their own condition; nothing is pre-set.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/glucose/presentation/health_art.dart';
import 'package:zad/features/glucose/presentation/health_context_screen.dart';
import 'package:zad/shared/glucose/data/health_context_repository.dart';

import '../../support/quiet_household.dart';

class _Remote implements HealthContextRemote {
  final Map<String, String> rows = <String, String>{};
  final List<(String, bool, String?)> writes = <(String, bool, String?)>[];

  @override
  Future<Map<String, String>> mine() async => <String, String>{...rows};

  @override
  Future<void> set(String condition, {required bool on, String? note}) async {
    writes.add((condition, on, note));
    on ? rows[condition] = note ?? '' : rows.remove(condition);
  }

  final Map<String, DateTime?> care = <String, DateTime?>{};
  final List<(String, String, int)> done = <(String, String, int)>[];

  @override
  Future<Map<String, DateTime?>> careChecks() async => <String, DateTime?>{
    ...care,
  };

  @override
  Future<void> markCareDone(
    String condition,
    String key,
    int everyDays,
    DateTime on,
  ) async {
    done.add((condition, key, everyDays));
    care[key] = on;
  }
}

void main() {
  final l = lookupZadL10n(const Locale('ar'));

  testWidgets('starts empty and writes only what the member says', (t) async {
    t.view.physicalSize = const Size(1200, 3000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final remote = _Remote();
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          ...quietOrbOverrides,
          healthContextRemoteProvider.overrideWithValue(remote),
        ],
        child: const MaterialApp(
          locale: Locale('ar'),
          localizationsDelegates: ZadL10n.localizationsDelegates,
          supportedLocales: ZadL10n.supportedLocales,
          home: HealthContextScreen(),
        ),
      ),
    );
    await t.pumpAndSettle();
    // One page per condition, each with Zado holding what it is about.
    expect(find.byType(HealthArt), findsOneWidget);
    expect(
      t
          .widgetList<SwitchListTile>(find.byType(SwitchListTile))
          .map((s) => s.value),
      everyElement(isFalse),
    );
    expect(remote.writes, isEmpty);
    await t.tap(find.widgetWithText(ChoiceChip, l.hcBadgeAllergy));
    await t.pumpAndSettle();

    await t.tap(find.text(l.hcAllergy));
    await t.pumpAndSettle();
    await t.tap(find.text(l.hcAllergenPeanuts));
    await t.pumpAndSettle();
    expect(remote.writes, <(String, bool, String?)>[
      ('allergy', true, null),
      ('allergy', true, 'peanuts'),
    ]);

    await t.tap(find.text(l.hcAllergy));
    await t.pumpAndSettle();
    expect(remote.rows, isEmpty);
  });

  testWidgets(
    'shows my check-ups for a declared condition and marks one done',
    (t) async {
      t.view.physicalSize = const Size(1200, 4000);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final remote = _Remote()
        ..rows['diabetes'] = ''
        ..care['hba1c'] = DateTime(2025);
      await t.pumpWidget(
        ProviderScope(
          overrides: [
            ...quietOrbOverrides,
            healthContextRemoteProvider.overrideWithValue(remote),
          ],
          child: const MaterialApp(
            locale: Locale('ar'),
            localizationsDelegates: ZadL10n.localizationsDelegates,
            supportedLocales: ZadL10n.supportedLocales,
            home: HealthContextScreen(),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text(l.careTitle), findsOneWidget);
      expect(find.text(l.careCheckHba1c), findsOneWidget);
      expect(find.textContaining(l.careOverdue), findsWidgets);
      expect(find.text(l.careAskDoctor), findsOneWidget);
      await t.tap(find.widgetWithText(TextButton, l.careMarkDone).first);
      await t.pumpAndSettle();
      expect(remote.done, <(String, String, int)>[('diabetes', 'hba1c', 90)]);
    },
  );
}
