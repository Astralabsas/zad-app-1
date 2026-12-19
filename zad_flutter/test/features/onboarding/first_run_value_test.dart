// 5.3 — First-run-to-first-value readiness: a new user can move from welcome
// through introduction and first steps to actionable home value in minimal
// taps with zero dead-ends.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/app_language.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/onboarding/application/first_steps_controller.dart';
import 'package:zad/features/onboarding/application/intro_controller.dart';
import 'package:zad/features/onboarding/application/introduction_gate.dart';
import 'package:zad/features/onboarding/presentation/first_steps_screen.dart';
import 'package:zad/features/onboarding/presentation/intro_screen.dart';
import 'package:zad/features/onboarding/presentation/introduce_yourself_screen.dart';
import 'package:zad/shared/auth/application/auth_controller.dart';
import 'package:zad/shared/brain/application/memory_controller.dart';
import 'package:zad/shared/brain/data/memory_repository.dart';
import 'package:zad/shared/brain/domain/customer_profile.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/navigation/zad_slots.dart';
import 'package:zad/shared/profile/application/profile_controller.dart';
import 'package:zad/shared/session/product_events.dart';
import 'package:zad/shared/transactions/application/transactions_controller.dart';
import 'package:zad/shared/transactions/domain/transaction.dart';

class _IntroSeen extends IntroController {
  @override
  bool build() => false;

  @override
  void markSeen() => state = true;
}

class _Memory extends MemoryController {
  new({this.failOnce = false});

  bool failOnce;
  CustomerProfile? saved;

  @override
  MemoryView build() => const MemoryView(
    snapshot: MemorySnapshot(),
    hasFetched: true,
  );

  @override
  Future<void> refresh() async {}

  @override
  Future<MemoryWriteFailure?> saveProfile(CustomerProfile profile) async {
    if (failOnce) {
      failOnce = false;
      return MemoryWriteFailure.offline;
    }
    saved = profile;
    state = state.copyWith(snapshot: MemorySnapshot(profile: profile));
    return null;
  }
}

class _Steps extends FirstStepsController {
  @override
  bool build() => false;

  @override
  void arm() => state = true;

  @override
  void finish() => state = false;
}

class _Profile extends ProfileController {
  @override
  ProfileView build() => const ProfileView(name: 'سارة');
}

class _Txns extends TransactionsController {
  @override
  TransactionsView build() => const TransactionsView();

  @override
  Future<void> refresh({bool force = false}) async {}

  void addSample(ZadTransaction txn) {
    state = TransactionsView(rows: <ZadTransaction>[...state.rows, txn]);
  }
}

final ZadTransaction _firstExpense = ZadTransaction.fromJson(<String, dynamic>{
  'id': 'first-1',
  'user_id': 'u-new',
  'amount': 65,
  'title': 'فطار',
  'created_at': '2026-12-18T09:00:00Z',
  'txn_kind': 'expense',
  'is_expense': true,
});

/// Mirrors ZadAuthGate's post-sign-up progression from introduction -> first
/// steps -> actionable home value.
class _FirstRunFlow extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(needsIntroductionProvider)) {
      return const IntroduceYourselfScreen();
    }
    if (ref.watch(firstStepsDueProvider)) {
      return const FirstStepsScreen();
    }
    final txns = ref.watch(transactionsControllerProvider).rows;
    return Scaffold(
      key: const ValueKey<String>('home-value-ready'),
      body: Column(
        children: <Widget>[
          const Text('home-ready'),
          Text('expenses:${txns.length}'),
        ],
      ),
    );
  }
}

void main() {
  late List<String> events;
  late Future<bool> Function(WidgetRef) savedAllowed;
  late Future<bool> Function(WidgetRef) savedAsk;
  late Future<void> Function(BuildContext) savedQuickExpense;
  late Widget Function({ValueChanged<bool>? onLinked}) savedTelegram;

  setUp(() {
    events = <String>[];
    savedAllowed = ZadScreens.notificationsAllowed;
    savedAsk = ZadScreens.askNotifications;
    savedQuickExpense = ZadScreens.showQuickExpenseSheet;
    savedTelegram = ZadSlots.telegramBindingSection;
    ZadScreens.notificationsAllowed = (_) async => false;
    ZadScreens.askNotifications = (_) async => true;
    ZadSlots.telegramBindingSection = ({onLinked}) =>
        const SizedBox(key: ValueKey<String>('telegram-slot'));
  });

  tearDown(() {
    ZadScreens.notificationsAllowed = savedAllowed;
    ZadScreens.askNotifications = savedAsk;
    ZadScreens.showQuickExpenseSheet = savedQuickExpense;
    ZadSlots.telegramBindingSection = savedTelegram;
  });

  testWidgets('welcome carousel reaches sign-up in one tap without dead-ends', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(720, 1280)
      ..devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final container = ProviderContainer(
      overrides: [
        phoneLocaleProvider.overrideWithValue(const Locale('ar')),
        introSeenProvider.overrideWith(_IntroSeen.new),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          locale: const Locale('ar'),
          supportedLocales: kZadLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: const IntroScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(container.read(introSeenProvider), isFalse);
    await tester.tap(find.text('تخطي'));
    await tester.pump();
    expect(container.read(introSeenProvider), isTrue);
    expect(container.read(authControllerProvider).mode, AuthMode.signIn);
  });

  testWidgets(
    'new user completes setup to first expense and home in minimal taps',
    (tester) async {
      tester.view
        ..physicalSize = const Size(1080, 5200)
        ..devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);

      final memory = _Memory();
      final txns = _Txns();
      ZadScreens.showQuickExpenseSheet = (_) async =>
          txns.addSample(_firstExpense);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            kidsModeActiveProvider.overrideWithValue(false),
            memoryControllerProvider.overrideWith(() => memory),
            profileControllerProvider.overrideWith(_Profile.new),
            firstStepsControllerProvider.overrideWith(_Steps.new),
            transactionsControllerProvider.overrideWith(() => txns),
            productEventsProvider.overrideWithValue(
              ProductEvents(
                send: (name) async => events.add(name),
                signedIn: () => true,
              ),
            ),
          ],
          child: const MaterialApp(
            locale: Locale('ar'),
            supportedLocales: kZadLocales,
            localizationsDelegates: ZadL10n.localizationsDelegates,
            home: _FirstRunFlow(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      var taps = 0;
      Future<void> tap(Finder f) async {
        await tester.ensureVisible(f);
        await tester.tap(f);
        taps++;
        await tester.pump();
      }

      // Step 1: IntroduceYourselfScreen (4 taps total).
      expect(find.byType(IntroduceYourselfScreen), findsOneWidget);
      await tap(find.text('أم'));
      await tap(find.text('أولادي'));
      await tap(find.text('4'));
      await tap(find.text('يلا بينا'));
      await tester.pumpAndSettle();

      expect(memory.saved?.preferredName, 'سارة');
      expect(memory.saved?.gender, 'female');
      expect(memory.saved?.householdSize, 4);

      // Step 2: FirstStepsScreen -> record first expense + enable alerts.
      expect(find.byType(FirstStepsScreen), findsOneWidget);
      await tap(find.text('سجّل مصروف'));
      await tester.pump();
      expect(find.text('اتسجل ✓'), findsOneWidget);
      expect(events, contains('onboarding.first_expense'));

      await tap(find.text('فعّل'));
      await tester.pump();
      expect(find.text('متفعّلة ✓'), findsOneWidget);

      // Step 3: Land on actionable home value.
      await tap(find.text('يلا على زاد'));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('home-value-ready')),
        findsOneWidget,
      );
      expect(find.text('expenses:1'), findsOneWidget);
      expect(events, contains('onboarding.done'));
      expect(taps, lessThanOrEqualTo(8));
    },
  );

  testWidgets('fast skip path reaches home without getting blocked', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(1080, 5200)
      ..devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          kidsModeActiveProvider.overrideWithValue(false),
          memoryControllerProvider.overrideWith(_Memory.new),
          profileControllerProvider.overrideWith(_Profile.new),
          firstStepsControllerProvider.overrideWith(_Steps.new),
          transactionsControllerProvider.overrideWith(_Txns.new),
          productEventsProvider.overrideWithValue(
            ProductEvents(
              send: (name) async => events.add(name),
              signedIn: () => true,
            ),
          ),
        ],
        child: const MaterialApp(
          locale: Locale('ar'),
          supportedLocales: kZadLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          home: _FirstRunFlow(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Living alone auto-fills household size = 1.
    await tester.tap(find.text('ست'));
    await tester.pump();
    await tester.tap(find.text('عايش لوحدي'));
    await tester.pump();
    await tester.tap(find.text('محدش — مسؤول عن نفسي بس'));
    await tester.pump();
    await tester.ensureVisible(find.text('يلا بينا'));
    await tester.tap(find.text('يلا بينا'));
    await tester.pumpAndSettle();

    expect(find.byType(FirstStepsScreen), findsOneWidget);
    await tester.tap(find.text('كمّل بعدين — افتح زاد'));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey<String>('home-value-ready')),
      findsOneWidget,
    );
    expect(events, contains('onboarding.later'));
  });

  testWidgets('transient save error recovers cleanly without dead-end', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(1080, 5200)
      ..devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);

    final memory = _Memory(failOnce: true);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          kidsModeActiveProvider.overrideWithValue(false),
          memoryControllerProvider.overrideWith(() => memory),
          profileControllerProvider.overrideWith(_Profile.new),
          firstStepsControllerProvider.overrideWith(_Steps.new),
          transactionsControllerProvider.overrideWith(_Txns.new),
          productEventsProvider.overrideWithValue(
            ProductEvents(
              send: (name) async => events.add(name),
              signedIn: () => true,
            ),
          ),
        ],
        child: const MaterialApp(
          locale: Locale('ar'),
          supportedLocales: kZadLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          home: _FirstRunFlow(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('أب'));
    await tester.pump();
    await tester.tap(find.text('أولادي'));
    await tester.pump();
    await tester.ensureVisible(find.text('3'));
    await tester.tap(find.text('3'));
    await tester.pump();

    // First save fails -> stays on screen, button re-enabled for retry.
    await tester.ensureVisible(find.text('يلا بينا'));
    await tester.tap(find.text('يلا بينا'));
    await tester.pumpAndSettle();
    expect(find.byType(IntroduceYourselfScreen), findsOneWidget);
    expect(
      find.text('مقدرتش أحفظ — اتأكد من النت وجرّب تاني.'),
      findsOneWidget,
    );

    // Retry succeeds -> moves straight into FirstStepsScreen.
    await tester.ensureVisible(find.text('يلا بينا'));
    await tester.tap(find.text('يلا بينا'));
    await tester.pumpAndSettle();
    expect(find.byType(FirstStepsScreen), findsOneWidget);
  });
}
