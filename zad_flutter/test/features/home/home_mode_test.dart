import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/onboarding/application/first_steps_controller.dart';
import 'package:zad/features/onboarding/presentation/introduce_yourself_screen.dart';
import 'package:zad/shared/brain/application/memory_controller.dart';
import 'package:zad/shared/brain/data/memory_repository.dart';
import 'package:zad/shared/brain/domain/customer_profile.dart';
import 'package:zad/shared/brain/domain/home_signals.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/data/family_repository.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/home_mode/home_mode.dart';
import 'package:zad/shared/profile/application/profile_controller.dart';

class _Fam extends FamilyController {
  new(this.year);
  final int? year;

  @override
  FamilyView build() => FamilyView(
    status: InFamily(
      Family(
        id: 'f',
        inviteCode: '',
        members: <FamilyMember>[
          FamilyMember(
            id: 'm',
            userId: 'u1',
            role: FamilyRole.admin,
            alias: 'a',
            birthYear: year,
          ),
        ],
      ),
    ),
    userId: 'u1',
  );
}

// No box under a unit test: the flag lives in memory.
class _Mem extends HomeModeSuggested {
  @override
  void done() => state = true;
}

class _IntroMemory extends MemoryController {
  @override
  MemoryView build() =>
      const MemoryView(snapshot: MemorySnapshot(), hasFetched: true);

  @override
  Future<void> refresh() async {}

  @override
  Future<MemoryWriteFailure?> saveProfile(CustomerProfile profile) async =>
      null;
}

class _IntroProfile extends ProfileController {
  @override
  ProfileView build() => const ProfileView(name: 'تيتة');
}

class _IntroSteps extends FirstStepsController {
  @override
  bool build() => false;

  @override
  void arm() {}
}

ProviderContainer _c(int? year) => ProviderContainer(
  overrides: [
    familyControllerProvider.overrideWith(() => _Fam(year)),
    homeModeSuggestedProvider.overrideWith(_Mem.new),
    nowProvider.overrideWithValue(() => DateTime(2026, 12, 14)),
  ],
);

void main() {
  test('suggests simple at 60 or more, once', () {
    final c = _c(1966);
    addTearDown(c.dispose);
    expect(c.read(homeModeProvider), HomeMode.current);
    expect(c.read(homeModeSuggestProvider), isTrue);
    c.read(homeModeSuggestedProvider.notifier).done();
    expect(c.read(homeModeSuggestProvider), isFalse);
  });

  test('nothing under 60 or without a birth year', () {
    for (final year in <int?>[1967, 1990, null]) {
      final c = _c(year);
      addTearDown(c.dispose);
      expect(c.read(homeModeSuggestProvider), isFalse, reason: '$year');
    }
  });

  group('rankSmartHomeGroups', () {
    test('uses deterministic fallback when no signals or opens exist', () {
      expect(rankSmartHomeGroups(), const <HomeBlockGroup>[
        HomeBlockGroup.urgent,
        HomeBlockGroup.today,
        HomeBlockGroup.money,
        HomeBlockGroup.worlds,
      ]);
    });

    test('puts urgent first when money threat is DANGER or OVER', () {
      final order = rankSmartHomeGroups(
        signals: const HomeSignals(threat: 'DANGER'),
        screenOpens: const <String, int>{'prices': 20},
      );
      expect(order.first, HomeBlockGroup.urgent);
      expect(order[1], HomeBlockGroup.worlds);
      expect(order[2], HomeBlockGroup.money);
    });

    test(
      'puts urgent first when medicines are low or critical items exist',
      () {
        expect(
          rankSmartHomeGroups(
            signals: const HomeSignals(
              threat: 'SAFE',
              medicinesLow: <LowMedicine>[(name: 'Panadol', days: 2)],
            ),
            screenOpens: const <String, int>{'budget': 9},
          ),
          const <HomeBlockGroup>[
            HomeBlockGroup.urgent,
            HomeBlockGroup.money,
            HomeBlockGroup.today,
            HomeBlockGroup.worlds,
          ],
        );
        expect(
          rankSmartHomeGroups(
            hasCriticalItems: true,
            screenOpens: const <String, int>{'budget': 1},
          ).first,
          HomeBlockGroup.urgent,
        );
      },
    );

    test('prioritizes by screenOpens and WATCH signal when not urgent', () {
      expect(
        rankSmartHomeGroups(
          signals: const HomeSignals(threat: 'SAFE'),
          screenOpens: const <String, int>{'budget': 6, 'subscriptions': 3},
        ),
        const <HomeBlockGroup>[
          HomeBlockGroup.money,
          HomeBlockGroup.today,
          HomeBlockGroup.worlds,
          HomeBlockGroup.urgent,
        ],
      );

      expect(
        rankSmartHomeGroups(signals: const HomeSignals(threat: 'WATCH')),
        const <HomeBlockGroup>[
          HomeBlockGroup.money,
          HomeBlockGroup.today,
          HomeBlockGroup.worlds,
          HomeBlockGroup.urgent,
        ],
      );

      expect(
        rankSmartHomeGroups(
          screenOpens: const <String, int>{'prices': 7, 'offers': 4},
        ),
        const <HomeBlockGroup>[
          HomeBlockGroup.worlds,
          HomeBlockGroup.today,
          HomeBlockGroup.money,
          HomeBlockGroup.urgent,
        ],
      );
    });
  });

  group('topSectionsByOpens', () {
    const items = <String>[
      'inventory',
      'shopping',
      'appointments',
      'prayer',
      'budget',
      'pharmacy',
      'prices',
    ];

    test('falls back to original order when opens are empty', () {
      expect(
        topSectionsByOpens(items, (s) => s, const <String, int>{}),
        const <String>['inventory', 'shopping', 'appointments', 'prayer'],
      );
    });

    test('picks top 4 most-opened with stable tie-breaking', () {
      expect(
        topSectionsByOpens(items, (s) => s, const <String, int>{
          'prices': 9,
          'pharmacy': 5,
          'budget': 5,
        }),
        const <String>['prices', 'budget', 'pharmacy', 'inventory'],
      );
    });
  });

  testWidgets(
    'IntroduceYourselfScreen suggests Simple for grandparent without locking',
    (tester) async {
      final container = ProviderContainer(
        overrides: [
          memoryControllerProvider.overrideWith(_IntroMemory.new),
          profileControllerProvider.overrideWith(_IntroProfile.new),
          firstStepsControllerProvider.overrideWith(_IntroSteps.new),
        ],
      );
      addTearDown(container.dispose);

      tester.view
        ..physicalSize = const Size(1080, 5200)
        ..devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            locale: Locale('ar'),
            supportedLocales: ZadL10n.supportedLocales,
            localizationsDelegates: ZadL10n.localizationsDelegates,
            home: IntroduceYourselfScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('intro-simple-mode-hint')),
        findsNothing,
      );

      await tester.tap(find.text('جد/جدة'));
      await tester.pump();
      expect(
        find.byKey(const ValueKey<String>('intro-simple-mode-hint')),
        findsOneWidget,
      );
      expect(container.read(homeModeProvider), HomeMode.current);

      await tester.tap(find.byKey(const ValueKey<String>('intro-simple-try')));
      await tester.pump();
      expect(container.read(homeModeProvider), HomeMode.simple);

      // User can still switch away immediately.
      await tester.tap(find.byKey(const ValueKey<String>('intro-simple-keep')));
      await tester.pump();
      expect(container.read(homeModeProvider), HomeMode.current);

      // Picking a different role hides the grandparent hint.
      await tester.tap(find.text('أب'));
      await tester.pump();
      expect(
        find.byKey(const ValueKey<String>('intro-simple-mode-hint')),
        findsNothing,
      );
    },
  );
}
