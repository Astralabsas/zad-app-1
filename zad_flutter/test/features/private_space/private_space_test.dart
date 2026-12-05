// «حاجتي أنا» (items 9 + 57): the encryption, what leaves the repository, the
// recovery key on a new phone, who sees the space at all, and the estimate.
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:zad/core/data/providers.dart';
import 'package:zad/features/private_space/application/private_space_controller.dart';
import 'package:zad/features/private_space/data/private_cipher.dart';
import 'package:zad/features/private_space/data/private_rows_remote.dart';
import 'package:zad/features/private_space/data/private_space_repository.dart';
import 'package:zad/features/private_space/domain/cycle_estimate.dart';
import 'package:zad/features/private_space/domain/private_entry.dart';
import 'package:zad/features/private_space/presentation/private_space_screen.dart';
import 'package:zad/shared/alerts/application/local_reminders.dart';
import 'package:zad/shared/bank/data/device_send_key.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/data/family_repository.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/market/application/account_time_zone.dart';

class _Server implements PrivateRowsRemote {
  final Map<String, String> rows = <String, String>{};

  /// Everything ever sent up.
  final List<String> sent = <String>[];

  bool down = false;

  void _check() {
    if (down) throw StateError('offline');
  }

  @override
  Future<List<PrivateRow>> fetch() async {
    _check();
    return <PrivateRow>[
      for (final e in rows.entries) (id: e.key, blob: e.value),
    ];
  }

  @override
  Future<void> put(PrivateRow row) async {
    _check();
    sent.add('${row.id} ${row.blob}');
    rows[row.id] = row.blob;
  }

  @override
  Future<void> delete(String id) async => rows.remove(id);

  @override
  Future<void> deleteAll() async => rows.clear();
}

class _Vault implements DeviceKeyVault {
  final Map<String, String> values = <String, String>{};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> delete(String key) async => values.remove(key);
}

class _Family extends FamilyController {
  new(this.status);

  final FamilyStatus status;

  @override
  FamilyView build() => FamilyView(status: status, userId: 'u1');
}

class _Kids extends KidsModeController {
  new({required this.manual});

  final bool manual;

  @override
  KidsModeState build() => (manual: manual, pinUnlocked: false);
}

class _Reminders extends LocalReminders {
  new(super._ref, this.days);

  final List<DateTime?> days;

  @override
  Future<void> syncPrivateReminder(DateTime? day, String text) async =>
      days.add(day);
}

InFamily _asRole(FamilyRole role) => InFamily(
  Family(
    id: 'f1',
    inviteCode: 'x',
    members: <FamilyMember>[
      FamilyMember(id: 'm1', userId: 'u1', role: role, alias: 'a'),
    ],
  ),
);

List<Override> _overrides(
  _Server server,
  _Vault vault, {
  FamilyStatus status = const NoFamily(),
  bool kidsMode = false,
  List<DateTime?>? reminders,
}) => <Override>[
  privateRowsRemoteProvider.overrideWithValue(server),
  privateVaultProvider.overrideWithValue(vault),
  signedInUserIdProvider.overrideWithValue(() => 'u1'),
  nowProvider.overrideWithValue(() => DateTime.utc(2026, 12, 5, 12)),
  accountTimeZoneProvider.overrideWithValue('Africa/Cairo'),
  familyControllerProvider.overrideWith(() => _Family(status)),
  kidsModeProvider.overrideWith(() => _Kids(manual: kidsMode)),
  localRemindersProvider.overrideWith(
    (ref) => _Reminders(ref, reminders ?? <DateTime?>[]),
  ),
];

/// One phone: its own keystore, the shared server.
(ProviderContainer, PrivateSpaceController Function()) _phone(
  _Server server,
  _Vault vault,
) {
  final container = ProviderContainer(overrides: _overrides(server, vault));
  addTearDown(container.dispose);
  // Keeps the autoDispose controller alive between reads.
  container.listen(privateSpaceControllerProvider, (_, _) {});
  return (
    container,
    () => container.read(privateSpaceControllerProvider.notifier),
  );
}

Future<void> _settle() => Future<void>.delayed(Duration.zero);

const String _secret = 'a very private sentence';

void main() {
  setUpAll(() async {
    tz_data.initializeTimeZones();
    await initializeDateFormatting('ar');
  });

  group('cipher', () {
    final key = newPrivateKey();
    const json = <String, dynamic>{'k': 'note', 't': _secret};

    test('round-trips, with a new nonce every time', () async {
      final a = await sealRow(json, key: key, userId: 'u1', rowId: 'r1');
      final b = await sealRow(json, key: key, userId: 'u1', rowId: 'r1');
      expect(a, isNot(b));
      expect(await openRow(a, key: key, userId: 'u1', rowId: 'r1'), json);
      expect(latin1.decode(base64.decode(a)).contains(_secret), isFalse);
    });

    test('another key, row, owner or a changed byte opens nothing', () async {
      final blob = await sealRow(json, key: key, userId: 'u1', rowId: 'r1');
      expect(
        await openRow(blob, key: newPrivateKey(), userId: 'u1', rowId: 'r1'),
        isNull,
      );
      expect(await openRow(blob, key: key, userId: 'u1', rowId: 'r2'), isNull);
      expect(await openRow(blob, key: key, userId: 'u2', rowId: 'r1'), isNull);
      final bytes = base64.decode(blob);
      bytes[30] ^= 1;
      expect(
        await openRow(
          base64.encode(bytes),
          key: key,
          userId: 'u1',
          rowId: 'r1',
        ),
        isNull,
      );
      expect(
        await openRow('not base64!', key: key, userId: 'u1', rowId: 'r1'),
        isNull,
      );
    });

    test('the recovery key is the key, forgiving of typing, not of typos', () {
      final fixed = Uint8List.fromList(List<int>.generate(32, (i) => i * 7));
      for (final k in <Uint8List>[key, fixed, Uint8List(32)]) {
        final text = recoveryKeyOf(k);
        expect(text.replaceAll('-', ''), hasLength(55));
        expect(keyFromRecovery(text), k);
        expect(keyFromRecovery(' ${text.toLowerCase()} '), k);
        expect(keyFromRecovery(text.replaceAll('-', ' ')), k);
        expect(keyFromRecovery(text.substring(1)), isNull);
      }
      final text = recoveryKeyOf(fixed);
      final other = text[0] == '2' ? '3' : '2';
      expect(keyFromRecovery(other + text.substring(1)), isNull);
    });
  });

  group('space', () {
    test('only ciphertext leaves; a new phone restores with the key', () async {
      final server = _Server();
      final vault = _Vault();
      final (_, first) = _phone(server, vault);
      await _settle();
      final key = newPrivateKey();
      expect(await first().activate(key, '1234'), isTrue);
      expect(
        await first().save(
          PrivateEntry(
            id: first().newId(),
            kind: PrivateKind.cycle,
            text: _secret,
            day: DateTime.utc(2026, 11, 3),
            symptoms: const <String>['cramps'],
            severe: true,
          ),
        ),
        isTrue,
      );

      // The marker and the entry, nothing readable in either.
      expect(server.sent, hasLength(2));
      for (final line in server.sent) {
        final raw = latin1.decode(base64.decode(line.split(' ')[1]));
        for (final word in <String>[
          _secret,
          'cycle',
          'cramps',
          '2026-11-03',
          'check',
        ]) {
          expect(line.contains(word), isFalse);
          expect(raw.contains(word), isFalse);
        }
      }
      // The keystore holds the key and the PIN's hash, no entry and no PIN.
      expect(vault.values.values.join().contains(_secret), isFalse);
      expect(vault.values.values, isNot(contains('1234')));

      final newVault = _Vault();
      final (phone, second) = _phone(server, newVault);
      await _settle();
      PrivateSpaceState state() => phone.read(privateSpaceControllerProvider);
      expect(state().stage, PrivateStage.restore);
      expect(state().entries, isEmpty);
      expect(await second().restore('hello', '9999'), RestoreResult.mistyped);
      expect(
        await second().restore(recoveryKeyOf(newPrivateKey()), '9999'),
        RestoreResult.wrongKey,
      );
      expect(newVault.values, isEmpty);
      expect(
        await second().restore(recoveryKeyOf(key), '9999'),
        RestoreResult.ok,
      );
      expect(state().stage, PrivateStage.open);
      // The marker is not an entry.
      expect(state().entries.single.text, _secret);
      expect(state().entries.single.severe, isTrue);
    });

    test('locked until the PIN; locking drops what was decrypted', () async {
      final server = _Server();
      final vault = _Vault();
      final (_, first) = _phone(server, vault);
      await _settle();
      await first().activate(newPrivateKey(), '1234');
      await first().save(
        PrivateEntry(id: first().newId(), kind: PrivateKind.note, text: 'x'),
      );

      final (phone, again) = _phone(server, vault);
      await _settle();
      await _settle();
      PrivateSpaceState state() => phone.read(privateSpaceControllerProvider);
      expect(state().stage, PrivateStage.locked);
      expect(state().entries, isEmpty);
      expect(again().recoveryKey, isNull);
      expect(await again().unlock('0000'), isFalse);
      expect(state().stage, PrivateStage.locked);
      // A second miss at once is inside the wait.
      expect(await again().unlock('1234'), isFalse);
      expect(await again().pinWait(), greaterThan(Duration.zero));
      vault.values.remove('private_space_fails_u1');
      expect(await again().unlock('1234'), isTrue);
      expect(state().entries, hasLength(1));
      again().lock();
      expect(state().entries, isEmpty);
      expect(again().recoveryKey, isNull);
      expect(
        await again().save(
          const PrivateEntry(id: 'z', kind: PrivateKind.note, text: 'no'),
        ),
        isFalse,
      );
    });

    test('wipe leaves nothing; offline is not "never activated"', () async {
      final server = _Server();
      final vault = _Vault();
      final (phone, c) = _phone(server, vault);
      await _settle();
      await c().activate(newPrivateKey(), '1234');
      server.down = true;
      await c().load();
      expect(
        phone.read(privateSpaceControllerProvider).stage,
        PrivateStage.failed,
      );
      server.down = false;
      expect(await c().wipe(), isTrue);
      expect(server.rows, isEmpty);
      expect(vault.values, isEmpty);
    });
  });

  group('who has a space at all', () {
    test('not a child, not kids mode, not before the family is read', () {
      bool allowed(FamilyStatus status, {bool kids = false}) {
        final c = ProviderContainer(
          overrides: _overrides(
            _Server(),
            _Vault(),
            status: status,
            kidsMode: kids,
          ),
        );
        addTearDown(c.dispose);
        return c.read(privateSpaceAllowedProvider);
      }

      expect(allowed(const NoFamily()), isTrue);
      expect(allowed(_asRole(FamilyRole.admin)), isTrue);
      expect(allowed(_asRole(FamilyRole.child)), isFalse);
      expect(allowed(const NoFamily(), kids: true), isFalse);
      expect(allowed(const FamilyUnknown()), isFalse);
    });

    testWidgets('a child gets an empty page and nothing is read', (t) async {
      final server = _Server()..down = true;
      await t.pumpWidget(
        ProviderScope(
          overrides: _overrides(
            server,
            _Vault(),
            status: _asRole(FamilyRole.child),
          ),
          child: const MaterialApp(home: PrivateSpaceScreen()),
        ),
      );
      await t.pumpAndSettle();
      expect(find.byType(Text), findsNothing);
    });
  });

  testWidgets('activation needs the key saved, then logs a period and sets '
      'the reminder; leaving the app locks it', (t) async {
    t.view.physicalSize = const Size(1000, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final server = _Server();
    final reminders = <DateTime?>[];
    await t.pumpWidget(
      ProviderScope(
        overrides: _overrides(server, _Vault(), reminders: reminders),
        child: const MaterialApp(home: PrivateSpaceScreen()),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('فعّل المساحة'));
    await t.pumpAndSettle();
    expect(find.text('انسخ المفتاح'), findsOneWidget);
    await t.enterText(find.byKey(const Key('psPin')), '1234');
    await t.enterText(find.byKey(const Key('psPinAgain')), '1234');
    await t.pump();
    final activate = find.widgetWithText(FilledButton, 'تفعيل');
    expect(t.widget<FilledButton>(activate).onPressed, isNull);
    await t.tap(find.text('حفظت المفتاح في مكان أمان'));
    await t.pump();
    await t.tap(activate);
    await t.pumpAndSettle();
    expect(server.rows, hasLength(1));

    final container = ProviderScope.containerOf(
      t.element(find.byType(PrivateSpaceScreen)),
    );
    final c = container.read(privateSpaceControllerProvider.notifier);
    for (final day in <DateTime>[
      DateTime.utc(2026, 11, 2),
      DateTime.utc(2026, 11, 30),
    ]) {
      await c.save(
        PrivateEntry(id: c.newId(), kind: PrivateKind.cycle, day: day),
      );
    }
    await c.setSupplyReminder(on: true);
    await t.pumpAndSettle();
    // 30 Nov + 26 days (the range's start) less 3.
    expect(reminders.last, DateTime.utc(2026, 12, 23));
    await t.tap(find.text('الدورة'));
    await t.pumpAndSettle();
    expect(find.textContaining('المدى المتوقع'), findsOneWidget);

    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    expect(
      container.read(privateSpaceControllerProvider).stage,
      PrivateStage.locked,
    );
    expect(find.textContaining('المدى المتوقع'), findsNothing);
  });

  group('estimate', () {
    DateTime d(int m, int day) => DateTime.utc(2026, m, day);

    test('needs two starts a plausible cycle apart', () {
      expect(estimateCycle(<DateTime>[]), isNull);
      expect(estimateCycle(<DateTime>[d(1, 1)]), isNull);
      expect(estimateCycle(<DateTime>[d(1, 1), d(1, 4)]), isNull);
      expect(estimateCycle(<DateTime>[d(1, 1), d(6, 1)]), isNull);
    });

    test('the middle length, at least two days either side', () {
      final e = estimateCycle(<DateTime>[d(1, 29), d(1, 1)])!;
      expect(e.expected, d(2, 26));
      expect(e.from, d(2, 24));
      expect(e.to, d(2, 28));
      expect(e.supplyDay, d(2, 21));
      expect(e.cycles, 1);
    });

    test('the range widens to what was seen; a missed log is ignored', () {
      // Lengths 26, 32, 29, then a 90-day gap.
      final starts = <DateTime>[d(1, 1)];
      for (final n in <int>[26, 32, 29, 90]) {
        starts.add(starts.last.add(Duration(days: n)));
      }
      final e = estimateCycle(starts)!;
      expect(e.cycles, 3);
      expect(e.expected, starts.last.add(const Duration(days: 29)));
      expect(e.from, starts.last.add(const Duration(days: 26)));
      expect(e.to, starts.last.add(const Duration(days: 32)));
      expect(e.isLate(e.to.add(const Duration(days: 7))), isFalse);
      expect(e.isLate(e.to.add(const Duration(days: 8))), isTrue);
    });
  });
}
