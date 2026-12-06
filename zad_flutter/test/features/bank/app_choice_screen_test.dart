// «زاد يقرا من إيه؟»: every launchable app can be picked, suggested first,
// the rest by name, with a search field.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/bank/presentation/app_choice_screen.dart';
import 'package:zad/shared/bank/application/bank_access_controller.dart';
import 'package:zad/shared/bank/data/notification_drain.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/worlds/world_scaffold.dart';
import 'package:zad_bank_listener/zad_bank_listener.dart';

import '../../support/quiet_household.dart';

class _Access extends BankAccessController {
  @override
  BankAccessState build() => const BankAccessState(granted: true, pending: 0);

  @override
  Future<void> refresh() async {}
}

class _Listener extends ZadBankListener {
  const new();

  @override
  Future<List<String>> chosenApps() async => const <String>[];

  @override
  Future<List<ReadableApp>> seenApps() async => const <ReadableApp>[];

  @override
  Future<List<ReadableApp>> installedApps(List<String> packages) async =>
      const <ReadableApp>[
        ReadableApp(packageName: 'com.talabat', label: 'Talabat'),
      ];

  @override
  Future<List<ReadableApp>> launchableApps() async => const <ReadableApp>[
    ReadableApp(packageName: 'com.talabat', label: 'Talabat'),
    ReadableApp(packageName: 'com.z.app', label: 'Zeta'),
    ReadableApp(packageName: 'com.a.app', label: 'Alpha'),
    ReadableApp(packageName: 'com.b.app'),
  ];
}

void main() {
  test('mergeOtherApps: no suggested, one row each, sorted by name', () {
    final merged = mergeOtherApps(
      suggested: const <ReadableApp>[ReadableApp(packageName: 'com.talabat')],
      launchable: const <ReadableApp>[
        ReadableApp(packageName: 'com.talabat', label: 'Talabat'),
        ReadableApp(packageName: 'com.z.app', label: 'Zeta'),
        ReadableApp(packageName: 'com.a.app', label: 'alpha'),
      ],
      seen: const <ReadableApp>[ReadableApp(packageName: 'com.z.app')],
      chosen: <String>{'com.gone'},
    );
    expect(merged.map((a) => a.packageName), <String>[
      'com.a.app',
      'com.gone',
      'com.z.app',
    ]);
    expect(merged.last.label, 'Zeta');
  });

  testWidgets('lists every launchable app and filters by the search', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...quietOrbOverrides,
          bankAccessControllerProvider.overrideWith(_Access.new),
          bankListenerProvider.overrideWithValue(const _Listener()),
          isChildRoleProvider.overrideWithValue(false),
          kidsModeActiveProvider.overrideWithValue(false),
        ],
        child: const MaterialApp(
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: AppChoiceScreen(),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey<String>('read-com.z.app')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      find.byKey(const ValueKey<String>('read-com.talabat')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('read-com.z.app')),
      findsOneWidget,
    );

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey<String>('app-choice-search')),
      -300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(
      find.byKey(const ValueKey<String>('app-choice-search')),
      'alp',
    );
    await tester.pump();
    expect(
      find.byKey(const ValueKey<String>('read-com.a.app')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey<String>('read-com.z.app')), findsNothing);
  });

  testWidgets('is a world; the open keyboard does not hide the search field', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(800, 1600)
      ..devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...quietOrbOverrides,
          bankAccessControllerProvider.overrideWith(_Access.new),
          bankListenerProvider.overrideWithValue(const _Listener()),
          isChildRoleProvider.overrideWithValue(false),
          kidsModeActiveProvider.overrideWithValue(false),
        ],
        child: const MaterialApp(
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: AppChoiceScreen(),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(ZadWorldScaffold), findsOneWidget);
    final search = find.byKey(const ValueKey<String>('app-choice-search'));
    await tester.scrollUntilVisible(
      search,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    // Keyboard: 300 logical px at the bottom of a 800 px tall window.
    tester.view.viewInsets = const FakeViewPadding(bottom: 600);
    await tester.pump();
    await tester.tap(search);
    await tester.pump(const Duration(milliseconds: 600));
    final box = tester.getRect(search);
    expect(box.bottom, lessThanOrEqualTo(800 - 300));
    expect(box.top, greaterThanOrEqualTo(0));
  });
}
