// The emergency card: the server's answer is kept, and with no signal the
// saved copy is what opens (with its date); with neither, the screen says so.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:zad/core/data/local/screen_cache.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/emergency/data/emergency_card_repository.dart';
import 'package:zad/features/emergency/domain/emergency_card.dart';
import 'package:zad/features/emergency/presentation/emergency_card_screen.dart';

const Map<String, dynamic> _server = <String, dynamic>{
  'generated_at': '2026-12-13T10:00:00Z',
  'ambulance': '123',
  'people': <Map<String, dynamic>>[
    <String, dynamic>{
      'person': 'أنا',
      'is_me': true,
      'conditions': <Map<String, dynamic>>[
        <String, dynamic>{'condition': 'allergy', 'note': 'بنسلين'},
      ],
      'medicines': <Map<String, dynamic>>[
        <String, dynamic>{
          'name': 'كونكور',
          'dosage': '5mg',
          'dose_times': null,
        },
      ],
      'phones': <Map<String, dynamic>>[
        <String, dynamic>{'label': 'emergency', 'number': '0100'},
      ],
    },
  ],
};

void main() {
  late Directory dir;
  late Box<String> box;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('zad_emergency');
    Hive.init(dir.path);
    box = await Hive.openBox<String>('documents');
  });
  tearDown(() async {
    await Hive.deleteFromDisk();
    await dir.delete(recursive: true);
  });

  test(
    'online: the card is returned and kept; offline: the kept copy comes back',
    () async {
      final cache = ScreenCache(box);
      final online = await loadEmergencyCard(
        fetch: () async => _server,
        cache: cache,
        userId: 'u1',
      );
      expect(online!.fromCache, isFalse);
      expect(online.card.people.single.medicines.single.name, 'كونكور');

      final offline = await loadEmergencyCard(
        fetch: () async => throw Exception('no signal'),
        cache: cache,
        userId: 'u1',
      );
      expect(offline!.fromCache, isTrue);
      expect(offline.card.ambulance, '123');
      expect(offline.card.people.single.conditions.single.note, 'بنسلين');
    },
  );

  test('offline with no saved copy, or for another account, is null', () async {
    final cache = ScreenCache(box);
    Future<Object?> down() async => throw Exception('no signal');
    expect(
      await loadEmergencyCard(fetch: down, cache: cache, userId: 'u1'),
      isNull,
    );
    await loadEmergencyCard(
      fetch: () async => _server,
      cache: cache,
      userId: 'u1',
    );
    expect(
      await loadEmergencyCard(fetch: down, cache: cache, userId: 'u2'),
      isNull,
    );
  });

  testWidgets(
    'offline render shows the saved copy, its date, and calls on tap',
    (tester) async {
      final calls = <String>[];
      final card = EmergencyCard.tryParse(_server)!;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            emergencyCardProvider.overrideWith(
              (ref) async => (card: card, fromCache: true),
            ),
          ],
          child: MaterialApp(
            locale: const Locale('ar'),
            localizationsDelegates: ZadL10n.localizationsDelegates,
            supportedLocales: ZadL10n.supportedLocales,
            home: EmergencyCardScreen(onCall: (n) async => calls.add(n)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('emergency-offline')), findsOneWidget);
      expect(find.text('كونكور · 5mg'), findsOneWidget);
      expect(find.text('حساسية: بنسلين'), findsOneWidget);
      await tester.tap(find.byKey(const Key('emergency-ambulance')));
      expect(calls, <String>['123']);
    },
  );

  testWidgets('no card and no copy says so', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [emergencyCardProvider.overrideWith((ref) async => null)],
        child: const MaterialApp(
          locale: Locale('ar'),
          localizationsDelegates: ZadL10n.localizationsDelegates,
          supportedLocales: ZadL10n.supportedLocales,
          home: EmergencyCardScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('مقدرتش أجيب الكارت'), findsOneWidget);
  });
}
