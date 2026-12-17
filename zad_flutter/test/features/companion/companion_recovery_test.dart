import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/companion/presentation/companion_studio_screen.dart';
import 'package:zad/shared/auth/application/session_controller.dart';
import 'package:zad/shared/campaigns/application/market_season.dart';
import 'package:zad/shared/companion/application/companion_controller.dart';
import 'package:zad/shared/companion/data/companion_remote.dart';
import 'package:zad/shared/companion/domain/companion_status.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/orb/application/orb_accessory_controller.dart';
import 'package:zad/shared/orb/domain/orb_accessory.dart';

import '../../shared/companion/companion_fakes.dart';

class _NoAccessory extends OrbAccessoryController {
  @override
  OrbAccessory build() => OrbAccessory.none;
}

class _RecoveryRemote extends FakeCompanionRemote {
  new(super.json);

  Exception? equipError;
  Exception? buyError;
  Exception? claimError;
  Completer<CompanionResult>? equipCompleter;

  @override
  Future<CompanionResult> equip(String item) {
    if (equipCompleter != null) {
      calls.add('equip:$item');
      return equipCompleter!.future;
    }
    if (equipError != null) return Future<CompanionResult>.error(equipError!);
    return super.equip(item);
  }

  @override
  Future<CompanionResult> buy(String item, {String? season}) {
    if (buyError != null) return Future<CompanionResult>.error(buyError!);
    return super.buy(item, season: season);
  }

  @override
  Future<CompanionResult> claimInvite(String code) {
    if (claimError != null) return Future<CompanionResult>.error(claimError!);
    return super.claimInvite(code);
  }
}

Future<_RecoveryRemote> _openStudio(
  WidgetTester tester, {
  Map<String, dynamic>? json,
}) async {
  final remote = _RecoveryRemote(json ?? statusJson());
  tester.view
    ..physicalSize = const Size(420, 2600)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sessionControllerProvider.overrideWith(SignedIn.new),
        companionRemoteProvider.overrideWithValue(remote),
        orbAccessoryProvider.overrideWith(_NoAccessory.new),
        marketSeasonProvider.overrideWithValue(null),
        kidsModeActiveProvider.overrideWithValue(false),
      ],
      child: MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: MaterialApp(
          theme: ZadTheme.light(),
          locale: const Locale('ar'),
          supportedLocales: ZadL10n.supportedLocales,
          localizationsDelegates: ZadL10n.localizationsDelegates,
          home: const CompanionStudioScreen(),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
  return remote;
}

void main() {
  testWidgets('equip timeout or error unblocks button so retry works', (
    tester,
  ) async {
    final remote = await _openStudio(
      tester,
      json: statusJson(owned: <String>['morning', 'zado', 'felfool']),
    );
    remote.equipError = TimeoutException('stalled');

    await tester.tap(find.text('البسه'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('البسه'), findsOneWidget);

    remote.equipError = null;
    await tester.tap(find.text('البسه'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(remote.calls, contains('equip:felfool'));
  });

  testWidgets('buy error unblocks button cleanly', (tester) async {
    final remote = await _openStudio(
      tester,
      json: statusJson(seeds: 5000),
    );
    remote.buyError = TimeoutException('stalled');

    await tester.tap(find.byKey(const ValueKey<String>('buy-felfool')));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('خده'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('buy-felfool')),
      findsOneWidget,
    );
  });

  testWidgets('in-flight equip ignores duplicate taps until finished', (
    tester,
  ) async {
    final remote = await _openStudio(
      tester,
      json: statusJson(
        owned: <String>['morning', 'zado', 'felfool', 'basbous'],
      ),
    );
    final pending = Completer<CompanionResult>();
    remote.equipCompleter = pending;

    await tester.tap(find.text('البسه').first);
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.tap(find.text('البسه').first);
    await tester.pump();
    expect(remote.calls.where((c) => c.startsWith('equip:')), hasLength(1));

    pending.complete((ok: true, reason: null, missing: null));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('switching tabs and scrolling wardrobe paints cleanly', (
    tester,
  ) async {
    await _openStudio(
      tester,
      json: statusJson(
        outfit: 'shemagh',
        owned: <String>['morning', 'zado', 'shemagh', 'sea'],
      ),
    );
    await tester.tap(find.text('اللبس'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.takeException(), isNull);
    expect(find.textContaining('اخلع'), findsOneWidget);

    await tester.tap(find.text('الخلفيات'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.takeException(), isNull);
  });

  test('controller recovers from TimeoutException on mutations', () async {
    final remote = _RecoveryRemote(statusJson())
      ..equipError = TimeoutException('equip timed out')
      ..buyError = TimeoutException('buy timed out')
      ..claimError = TimeoutException('claim timed out');
    final container = ProviderContainer(
      overrides: [
        sessionControllerProvider.overrideWith(SignedIn.new),
        companionRemoteProvider.overrideWithValue(remote),
      ],
    );
    addTearDown(container.dispose);
    final status = await container.read(companionProvider.future);
    expect(status, isA<CompanionStatus>());

    final notifier = container.read(companionProvider.notifier);
    expect((await notifier.equip('felfool')).ok, isFalse);
    expect((await notifier.buy('felfool')).ok, isFalse);
    expect((await notifier.claimInvite('ZAD-1111-2222')).ok, isFalse);
  });
}
