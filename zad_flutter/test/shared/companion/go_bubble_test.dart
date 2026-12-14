// 4b: Zado's «تعالى نروح …» bubble — which screen, once a day, tap and ×.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/shared/brain/data/home_signals_controller.dart';
import 'package:zad/shared/brain/domain/home_signals.dart';
import 'package:zad/shared/chat/domain/agent_screen.dart';
import 'package:zad/shared/companion/application/go_bubble.dart';
import 'package:zad/shared/companion/presentation/go_bubble.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';

class _Signals extends HomeSignalsController {
  new(this.value);
  final HomeSignals? value;
  @override
  HomeSignals? build() => value;
}

void main() {
  group('chooseGoTarget', () {
    test('needed now beats everything', () {
      const meds = HomeSignals(
        medicinesLow: <LowMedicine>[(name: 'x', days: 2)],
      );
      expect(
        chooseGoTarget(meds, const <String, int>{'pharmacy': 9}),
        AgentScreen.pharmacy,
      );
      expect(
        chooseGoTarget(const HomeSignals(threat: 'OVER'), const {}),
        AgentScreen.budget,
      );
    });

    test('then a screen not opened yet, then the most opened', () {
      final seen = <String, int>{
        for (final s in kGoBubbleScreens) s.wireName: 1,
      };
      expect(
        chooseGoTarget(null, <String, int>{...seen}..remove('shopping')),
        AgentScreen.shopping,
      );
      expect(
        chooseGoTarget(null, <String, int>{...seen, 'recipes': 5}),
        AgentScreen.recipes,
      );
    });
  });

  group('with a device store', () {
    late Directory dir;
    late Box<String> device;
    var day = DateTime(2026, 12, 14, 9);

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('zad_go_bubble');
      Hive.init(dir.path);
      device = await Hive.openBox<String>('device');
      day = DateTime(2026, 12, 14, 9);
    });

    tearDown(() async {
      await Hive.deleteFromDisk();
      await dir.delete(recursive: true);
    });

    ProviderContainer make() {
      final store = ZadLocalStore(
        outbox: device,
        transactions: device,
        documents: device,
        chat: device,
        inventory: device,
        shopping: device,
        pharmacy: device,
        subscriptions: device,
        device: device,
      );
      final c = ProviderContainer(
        overrides: [
          localStoreProvider.overrideWithValue(store),
          kidsModeActiveProvider.overrideWithValue(false),
          nowProvider.overrideWithValue(() => day),
          homeSignalsControllerProvider.overrideWith(() => _Signals(null)),
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    test('once a day, and again tomorrow', () async {
      expect(make().read(goBubbleProvider), AgentScreen.pharmacy);
      await pumpEventQueue(); // the day's mark reaches the box
      expect(make().read(goBubbleProvider), isNull);
      day = day.add(const Duration(days: 1));
      expect(make().read(goBubbleProvider), isNotNull);
    });

    test('off with the setting', () async {
      await device.put('fourth_wall_enabled', 'false');
      expect(make().read(goBubbleProvider), isNull);
    });
  });

  group('the bubble', () {
    Future<void> show(
      WidgetTester tester,
      void Function(AgentScreen) onGo,
    ) async {
      final c = ProviderContainer(
        overrides: [goBubbleProvider.overrideWith(_Pharmacy.new)],
      );
      addTearDown(c.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: MaterialApp(
            locale: const Locale('ar'),
            localizationsDelegates: ZadL10n.localizationsDelegates,
            supportedLocales: ZadL10n.supportedLocales,
            home: Scaffold(body: GoBubble(onGo: onGo)),
          ),
        ),
      );
    }

    final bubble = find.byKey(const ValueKey<String>('go-bubble'));

    testWidgets('a tap opens the screen and hides it', (tester) async {
      AgentScreen? opened;
      await show(tester, (s) => opened = s);
      expect(bubble, findsOneWidget);
      await tester.tap(find.byKey(const ValueKey<String>('go-bubble-open')));
      await tester.pump();
      expect(opened, AgentScreen.pharmacy);
      expect(bubble, findsNothing);
    });

    testWidgets('the x hides it without opening', (tester) async {
      AgentScreen? opened;
      await show(tester, (s) => opened = s);
      await tester.tap(find.byKey(const ValueKey<String>('go-bubble-close')));
      await tester.pump();
      expect(opened, isNull);
      expect(bubble, findsNothing);
    });
  });
}

class _Pharmacy extends GoBubbleController {
  @override
  AgentScreen? build() => AgentScreen.pharmacy;
}
