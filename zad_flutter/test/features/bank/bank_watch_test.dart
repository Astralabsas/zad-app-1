// ZAD_BANK_WATCH: a disconnected listener is down at once, the background
// pulse sends only problem states once a day, and Zado's bubble says so.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/home/domain/zad_status.dart';
import 'package:zad/shared/bank/application/bank_access_controller.dart';
import 'package:zad/shared/bank/data/bank_background_pulse.dart';
import 'package:zad/shared/bank/data/device_send_key.dart';
import 'package:zad/shared/companion/application/go_bubble.dart';
import 'package:zad/shared/companion/presentation/go_bubble.dart';

class _Vault implements DeviceKeyVault {
  final Map<String, String> m = <String, String>{};
  @override
  Future<String?> read(String key) async => m[key];
  @override
  Future<void> write(String key, String value) async => m[key] = value;
  @override
  Future<void> delete(String key) async => m.remove(key);
}

void main() {
  final now = DateTime.utc(2026, 12, 14, 12);
  BankAccessState reading({
    bool granted = true,
    DateTime? connected,
    DateTime? disconnected,
    DateTime? seen,
  }) => BankAccessState(
    granted: granted,
    pending: 0,
    lastCapturedAt: now,
    lastConnectedAt: connected ?? now.subtract(const Duration(hours: 2)),
    lastSeenAnyAt: seen ?? now.subtract(const Duration(minutes: 1)),
    lastDisconnectedAt: disconnected,
    checkedAt: now,
  );

  group('health', () {
    test('unbound for the grace is stalled now, not after 12 hours', () {
      final s = reading(disconnected: now.subtract(const Duration(minutes: 6)));
      expect(s.health, BankAccessHealth.stalled);
      expect(showBankBanner(s), isTrue);
      expect(s.isAlive(now), isFalse);
    });

    test('a quick rebind or a later bind is not a stop', () {
      expect(
        reading(disconnected: now.subtract(const Duration(minutes: 2))).health,
        BankAccessHealth.flowing,
      );
      expect(
        reading(
          connected: now.subtract(const Duration(minutes: 1)),
          disconnected: now.subtract(const Duration(minutes: 30)),
        ).health,
        BankAccessHealth.flowing,
      );
    });
  });

  group('background pulse', () {
    test('only a stop after working is sent', () {
      expect(backgroundPulseState(reading()), isNull);
      expect(backgroundPulseState(reading(granted: false)), 'off');
      expect(
        backgroundPulseState(
          reading(disconnected: now.subtract(const Duration(hours: 1))),
        ),
        'stalled',
      );
    });

    test('sent on change or after a day, forgotten when healthy', () async {
      final vault = _Vault();
      final sent = <Map<String, dynamic>>[];
      Future<bool> run(BankAccessState r, DateTime at) => runBackgroundPulse(
        reading: r,
        vault: vault,
        now: at,
        send: (b) async => sent.add(b),
      );
      final off = reading(granted: false);
      expect(await run(off, now), isTrue);
      expect(sent.single, {'action': 'bank_pulse', 'state': 'off'});
      expect(await run(off, now.add(const Duration(hours: 3))), isFalse);
      expect(await run(off, now.add(const Duration(hours: 25))), isTrue);
      expect(await run(reading(), now.add(const Duration(hours: 26))), isFalse);
      expect(vault.m, isEmpty);
      expect(await run(off, now.add(const Duration(hours: 27))), isTrue);
    });
  });

  group('the bubble', () {
    final stopped = reading(granted: false);
    Future<void> show(WidgetTester t, VoidCallback onBank) async {
      final c = ProviderContainer(
        overrides: [
          bankBubbleProvider.overrideWithValue(true),
          bankBatteryRestrictedProvider.overrideWith((ref) async => true),
        ],
      );
      addTearDown(c.dispose);
      await t.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: MaterialApp(
            locale: const Locale('ar'),
            localizationsDelegates: ZadL10n.localizationsDelegates,
            supportedLocales: ZadL10n.supportedLocales,
            home: Scaffold(
              body: GoBubble(onGo: (_) {}, onBank: onBank),
            ),
          ),
        ),
      );
      await t.pump();
    }

    testWidgets('says it and opens the enable screen', (t) async {
      var opened = 0;
      await show(t, () => opened++);
      expect(find.text('البنك وقف، تعالى نفعّله'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('bank-bubble-battery')),
        findsOneWidget,
      );
      await t.tap(find.byKey(const ValueKey<String>('bank-bubble-open')));
      expect(opened, 1);
      expect(stopped.stoppedAfterWorking, isTrue);
    });
  });
}
