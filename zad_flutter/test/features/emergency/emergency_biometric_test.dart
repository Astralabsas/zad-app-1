// The optional fingerprint/face lock: off by default, each person's own
// choice, and a phone that cannot check never keeps anyone out.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/data/local/screen_cache.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/emergency/data/emergency_card_repository.dart';
import 'package:zad/features/emergency/domain/emergency_card.dart';
import 'package:zad/features/emergency/presentation/emergency_card_screen.dart';
import 'package:zad/shared/biometric/biometric_gate.dart';

class _Gate implements BiometricGate {
  new({this.available = true, this.outcome = BiometricOutcome.passed});
  final bool available;
  BiometricOutcome outcome;
  int asked = 0;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<BiometricOutcome> authenticate(String reason) async {
    asked++;
    return outcome;
  }
}

class _MemCache extends ScreenCache {
  new() : super(null);
  final Map<String, List<Map<String, dynamic>>> _m = {};
  @override
  List<Map<String, dynamic>>? read(String screen, String? userId) =>
      _m[screen];
  @override
  Future<void> write(
    String screen,
    String? userId,
    List<Map<String, dynamic>> rows,
  ) async => _m[screen] = rows;
}

final EmergencyCard _card = EmergencyCard.tryParse(<String, dynamic>{
  'generated_at': '2026-12-13T10:00:00Z',
  'ambulance': '123',
  'people': <Map<String, dynamic>>[],
})!;

Future<void> _open(
  WidgetTester tester,
  _Gate gate,
  _MemCache cache,
) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        biometricGateProvider.overrideWithValue(gate),
        screenCacheProvider.overrideWithValue(cache),
        emergencyUserIdProvider.overrideWithValue('u1'),
        emergencyCardProvider.overrideWith(
          (ref) async => (card: _card, fromCache: true),
        ),
      ],
      child: const MaterialApp(
        locale: Locale('ar'),
        localizationsDelegates: ZadL10n.localizationsDelegates,
        supportedLocales: ZadL10n.supportedLocales,
        home: EmergencyCardScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  const ambulance = Key('emergency-ambulance');
  const toggle = Key('emergency-biometric-toggle');

  testWidgets('off by default: opens with no prompt', (tester) async {
    final gate = _Gate();
    await _open(tester, gate, _MemCache());
    expect(find.byKey(ambulance), findsOneWidget);
    expect(gate.asked, 0);
    expect(tester.widget<SwitchListTile>(find.byKey(toggle)).value, isFalse);
  });

  testWidgets('turning it on asks once, then it is kept', (tester) async {
    final gate = _Gate();
    final cache = _MemCache();
    await _open(tester, gate, cache);
    await tester.tap(find.byKey(toggle));
    await tester.pumpAndSettle();
    expect(gate.asked, 1);
    expect(emergencyBiometricOn(cache, 'u1'), isTrue);
  });

  testWidgets('turning it on and cancelling leaves it off', (tester) async {
    final gate = _Gate(outcome: BiometricOutcome.cancelled);
    final cache = _MemCache();
    await _open(tester, gate, cache);
    await tester.tap(find.byKey(toggle));
    await tester.pumpAndSettle();
    expect(emergencyBiometricOn(cache, 'u1'), isFalse);
  });

  testWidgets('on + success opens the card', (tester) async {
    final cache = _MemCache();
    await setEmergencyBiometric(cache, 'u1', on: true);
    final gate = _Gate();
    await _open(tester, gate, cache);
    expect(gate.asked, 1);
    expect(find.byKey(ambulance), findsOneWidget);
  });

  testWidgets('on + cancel stays out; retry can open it', (tester) async {
    final cache = _MemCache();
    await setEmergencyBiometric(cache, 'u1', on: true);
    final gate = _Gate(outcome: BiometricOutcome.cancelled);
    await _open(tester, gate, cache);
    expect(find.byKey(ambulance), findsNothing);
    gate.outcome = BiometricOutcome.passed;
    await tester.tap(find.byKey(const Key('emergency-unlock')));
    await tester.pumpAndSettle();
    expect(find.byKey(ambulance), findsOneWidget);
  });

  testWidgets('on but the phone cannot check: opens normally', (tester) async {
    final cache = _MemCache();
    await setEmergencyBiometric(cache, 'u1', on: true);
    final gate = _Gate(outcome: BiometricOutcome.unavailable);
    await _open(tester, gate, cache);
    expect(find.byKey(ambulance), findsOneWidget);
  });

  testWidgets('unsupported phone: no toggle, card opens', (tester) async {
    await _open(tester, _Gate(available: false), _MemCache());
    expect(find.byKey(ambulance), findsOneWidget);
    expect(find.byKey(toggle), findsNothing);
  });
}
