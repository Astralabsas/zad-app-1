// 8.9 the family vault: the cipher, the recovery code, what leaves the phone,
// the offline copy, the sign-out wipe, and who gets it at all.
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/features/family_vault/presentation/family_vault_screen.dart';
import 'package:zad/shared/bank/data/device_send_key.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/data/family_repository.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/family_vault/application/family_vault_controller.dart';
import 'package:zad/shared/family_vault/data/vault_crypto.dart';
import 'package:zad/shared/family_vault/data/vault_local.dart';
import 'package:zad/shared/family_vault/data/vault_remote.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';

// Cheap Argon2id so the tests are quick; production uses VaultKdf.standard.
const VaultKdf _cheap = VaultKdf(memoryKb: 64, iterations: 1, parallelism: 1);

class _Server implements VaultRemote {
  bool on = true;
  bool down = false;

  /// The write lands but its answer is lost.
  bool lostReply = false;

  /// Another adult's phone gets there first.
  bool raced = false;
  int calls = 0;
  WrappedKey? key;
  final Map<String, VaultRow> items = <String, VaultRow>{};

  /// Everything ever sent up, as text.
  final List<String> sent = <String>[];

  void _check() {
    calls++;
    if (down) throw StateError('offline');
  }

  @override
  Future<bool> enabled() async {
    _check();
    return on;
  }

  @override
  Future<WrappedKey?> fetchKey(String familyId) async {
    _check();
    return key;
  }

  @override
  Future<void> putKey(
    String familyId,
    WrappedKey wrapped, {
    bool replace = false,
  }) async {
    _check();
    if (raced) {
      key = (ct: 'x', nonce: 'x', salt: 'x', kdf: _cheap);
      throw StateError('duplicate key');
    }
    sent.add('$familyId ${wrapped.ct} ${wrapped.nonce} ${wrapped.salt}');
    key = wrapped;
    if (lostReply) throw StateError('timeout');
  }

  @override
  Future<List<VaultRow>> fetchItems(String familyId) async {
    _check();
    return items.values.toList();
  }

  @override
  Future<void> putItem(String familyId, VaultRow row) async {
    _check();
    sent.add('${row.id} ${row.ct} ${row.nonce}');
    items[row.id] = row;
  }

  @override
  Future<void> deleteItem(String id) async {
    _check();
    items.remove(id);
  }
}

class _Keystore implements DeviceKeyVault {
  final Map<String, String> values = <String, String>{};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> delete(String key) async => values.remove(key);
}

class _Copy implements VaultLocalCopy {
  final Map<String, List<VaultRow>> rows = <String, List<VaultRow>>{};

  @override
  List<VaultRow>? read(String familyId) => rows[familyId];

  @override
  Future<void> write(String familyId, List<VaultRow> r) async =>
      rows[familyId] = r;

  @override
  Future<void> clear(String familyId) async => rows.remove(familyId);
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

class _OpenVault extends FamilyVaultController {
  @override
  VaultState build() => const VaultState(VaultStage.open);

  @override
  Future<bool> save(VaultItem item) async => true;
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

class _Phone {
  new(
    this.server, {
    FamilyStatus? status,
    bool kids = false,
    _Keystore? keystore,
    _Copy? copy,
  }) : keystore = keystore ?? _Keystore(),
       copy = copy ?? _Copy() {
    overrides = <Override>[
      vaultRemoteProvider.overrideWithValue(server),
      vaultKeyStoreProvider.overrideWithValue(VaultKeyStore(this.keystore)),
      vaultLocalCopyProvider.overrideWithValue(this.copy),
      familyControllerProvider.overrideWith(
        () => _Family(status ?? _asRole(FamilyRole.admin)),
      ),
      kidsModeProvider.overrideWith(() => _Kids(manual: kids)),
    ];
  }

  final _Server server;
  final _Keystore keystore;
  final _Copy copy;
  late final List<Override> overrides;

  /// A fresh app start on this phone: a new container, the same storage.
  (ProviderContainer, FamilyVaultController Function()) start() {
    final c = ProviderContainer(overrides: overrides);
    addTearDown(c.dispose);
    c.listen(familyVaultControllerProvider, (_, _) {});
    FamilyVaultController ctl() {
      return c.read(familyVaultControllerProvider.notifier)..kdf = _cheap;
    }

    return (c, ctl);
  }
}

Future<void> _settle(ProviderContainer c) async {
  for (var i = 0; i < 200; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
    if (c.read(familyVaultControllerProvider).stage != VaultStage.loading) {
      return;
    }
  }
}

Future<(ProviderContainer, FamilyVaultController Function(), String)> _created(
  _Phone p,
) async {
  final (c, ctl) = p.start();
  await _settle(c);
  expect(c.read(familyVaultControllerProvider).stage, VaultStage.setup);
  expect(await ctl().create(), isTrue);
  final code = c.read(familyVaultControllerProvider).code!;
  await ctl().confirmCode();
  return (c, ctl, code);
}

void main() {
  group('the cipher', () {
    final key = newVaultKey();
    Future<VaultBox> seal(String id, {Uint8List? k}) => sealItem(
      <String, dynamic>{'t': 'passport', 'b': 'A1234567'},
      key: k ?? key,
      familyId: 'f1',
      itemId: id,
    );

    test('round trip, with a fresh nonce every time', () async {
      final a = await seal('i1');
      final b = await seal('i1');
      expect(a.nonce, isNot(b.nonce));
      expect(a.ct, isNot(b.ct));
      final back = await openItem(a, key: key, familyId: 'f1', itemId: 'i1');
      expect(back, <String, dynamic>{'t': 'passport', 'b': 'A1234567'});
    });

    test('a flipped byte fails', () async {
      final box = await seal('i1');
      final bytes = base64.decode(box.ct);
      bytes[3] ^= 1;
      final bad = (ct: base64.encode(bytes), nonce: box.nonce);
      expect(
        await openItem(bad, key: key, familyId: 'f1', itemId: 'i1'),
        isNull,
      );
    });

    test('a swapped item id, family or key fails', () async {
      final box = await seal('i1');
      expect(
        await openItem(box, key: key, familyId: 'f1', itemId: 'i2'),
        isNull,
      );
      expect(
        await openItem(box, key: key, familyId: 'f2', itemId: 'i1'),
        isNull,
      );
      expect(
        await openItem(box, key: newVaultKey(), familyId: 'f1', itemId: 'i1'),
        isNull,
      );
    });

    test('the code has at least 128 bits and survives mistyping', () {
      final code = newRecoveryCode();
      expect(cleanRecoveryCode(code), hasLength(kRecoveryChars));
      expect(kRecoveryChars * 5, greaterThanOrEqualTo(128));
      expect(
        cleanRecoveryCode(code.toLowerCase().replaceAll('-', ' ')),
        cleanRecoveryCode(code),
      );
      expect(cleanRecoveryCode('ABCD'), isNull);
      expect(newRecoveryCode(), isNot(code));
    });

    test('wrong code fails and the right code unwraps', () async {
      final code = cleanRecoveryCode(newRecoveryCode())!;
      final w = await wrapKey(key, code: code, familyId: 'f1', kdf: _cheap);
      expect(await unwrapKey(w, typed: code, familyId: 'f1'), key);
      final other = newRecoveryCode();
      expect(await unwrapKey(w, typed: other, familyId: 'f1'), isNull);
      expect(await unwrapKey(w, typed: code, familyId: 'f2'), isNull);
    });

    test('a hostile cost from the server is refused', () async {
      final code = cleanRecoveryCode(newRecoveryCode())!;
      final w = await wrapKey(key, code: code, familyId: 'f1', kdf: _cheap);
      final hostile = (
        ct: w.ct,
        nonce: w.nonce,
        salt: w.salt,
        kdf: const VaultKdf(memoryKb: 4000000, iterations: 1, parallelism: 1),
      );
      expect(await unwrapKey(hostile, typed: code, familyId: 'f1'), isNull);
    });
  });

  group('the vault', () {
    test('what is sent to the server holds no plaintext and no key', () async {
      final server = _Server();
      final p = _Phone(server);
      final (c, ctl, code) = await _created(p);
      expect(
        await ctl().save(
          const VaultItem(
            id: 'i1',
            title: 'Passport',
            body: 'SECRET-NUMBER-A1234567',
          ),
        ),
        isTrue,
      );
      final key = base64.decode(p.keystore.values['zad_vault_key:f1']!);
      final everything = server.sent.join('\n');
      for (final needle in <String>[
        'SECRET-NUMBER',
        'Passport',
        base64.encode(key),
        base64Url.encode(key),
        code,
        cleanRecoveryCode(code)!,
        key.map((b) => b.toRadixString(16).padLeft(2, '0')).join(),
      ]) {
        expect(everything.contains(needle), isFalse, reason: needle);
      }
      // The ciphertext opens with the key and says what we saved.
      final row = server.items['i1']!;
      final clear = await openItem(
        (ct: row.ct, nonce: row.nonce),
        key: Uint8List.fromList(key),
        familyId: 'f1',
        itemId: 'i1',
      );
      expect(clear!['b'], 'SECRET-NUMBER-A1234567');
      expect(c.read(familyVaultControllerProvider).items, hasLength(1));
    });

    test(
      'a second adult joins with the code; a wrong code opens nothing',
      () async {
        final server = _Server();
        final (_, ctl1, code) = await _created(_Phone(server));
        await ctl1().save(
          const VaultItem(id: 'i1', title: 'ID', body: 'card 99'),
        );

        final other = _Phone(server);
        final (c2, ctl2) = other.start();
        await _settle(c2);
        expect(c2.read(familyVaultControllerProvider).stage, VaultStage.join);
        expect(await ctl2().join(newRecoveryCode()), JoinResult.wrongCode);
        expect(c2.read(familyVaultControllerProvider).items, isEmpty);
        expect(other.keystore.values, isEmpty);
        expect(await ctl2().join(code.toLowerCase()), JoinResult.ok);
        final s = c2.read(familyVaultControllerProvider);
        expect(s.stage, VaultStage.open);
        expect(s.items.single.body, 'card 99');
      },
    );

    test(
      'a lost answer still shows the code, and it opens the vault',
      () async {
        final server = _Server()..lostReply = true;
        final (_, _, code) = await _created(_Phone(server));
        final (c2, ctl2) = _Phone(server).start();
        await _settle(c2);
        expect(await ctl2().join(code), JoinResult.ok);
      },
    );

    test('losing the race to another adult keeps no key', () async {
      final phone = _Phone(_Server()..raced = true);
      final (c, ctl) = phone.start();
      await _settle(c);
      expect(await ctl().create(), isFalse);
      expect(await VaultKeyStore(phone.keystore).read('f1'), isNull);
      await ctl().load();
      expect(c.read(familyVaultControllerProvider).stage, VaultStage.join);
    });

    test('a row the server swapped is never shown', () async {
      final server = _Server();
      final (_, ctl, code) = await _created(_Phone(server));
      await ctl().save(const VaultItem(id: 'i1', title: 'a', body: 'one'));
      await ctl().save(const VaultItem(id: 'i2', title: 'b', body: 'two'));
      final one = server.items['i1']!;
      server.items['i2'] = (id: 'i2', ct: one.ct, nonce: one.nonce);
      final (c2, ctl2) = _Phone(server).start();
      await _settle(c2);
      expect(await ctl2().join(code), JoinResult.failed);
      expect(c2.read(familyVaultControllerProvider).items, isEmpty);
    });

    test('it opens offline from the encrypted copy', () async {
      final server = _Server();
      final p = _Phone(server);
      final (_, ctl, _) = await _created(p);
      await ctl().save(const VaultItem(id: 'i1', title: 'ID', body: 'card 99'));
      server.down = true;
      final (c2, _) = p.start();
      await _settle(c2);
      final s = c2.read(familyVaultControllerProvider);
      expect(s.stage, VaultStage.open);
      expect(s.offline, isTrue);
      expect(s.items.single.body, 'card 99');
      // The copy on the phone is ciphertext.
      expect(
        p.copy.rows['f1']!.map((r) => r.ct).join().contains('card 99'),
        isFalse,
      );
      expect(
        await _ctl(c2).save(const VaultItem(id: 'i2', title: 'x', body: 'y')),
        isFalse,
      );
    });

    test(
      'sign-out wipes the key and the copy; the code says if unconfirmed',
      () async {
        final server = _Server();
        final p = _Phone(server);
        final (c, ctl) = p.start();
        await _settle(c);
        await ctl().create();
        final store = VaultKeyStore(p.keystore);
        expect(await store.hasUnconfirmed(), isTrue);
        await ctl().confirmCode();
        expect(await store.hasUnconfirmed(), isFalse);
        expect(p.keystore.values, isNotEmpty);
        await c.read(_wipe.future);
        expect(p.keystore.values, isEmpty);
        expect(p.copy.rows, isEmpty);
        // A new start has no key and, offline, nothing to show.
        server.down = true;
        final (c2, _) = p.start();
        await _settle(c2);
        expect(c2.read(familyVaultControllerProvider).stage, VaultStage.failed);
      },
    );
  });

  group('who gets it', () {
    Future<VaultStage> stageFor(_Phone p) async {
      final (c, _) = p.start();
      await _settle(c);
      return c.read(familyVaultControllerProvider).stage;
    }

    test('a child, kids mode and a switch that is off get nothing', () async {
      final server = _Server();
      final child = _Phone(server, status: _asRole(FamilyRole.child));
      expect(await stageFor(child), VaultStage.closed);
      expect(await stageFor(_Phone(server, kids: true)), VaultStage.closed);
      expect(server.calls, 0, reason: 'nothing was even asked');
      expect(child.keystore.values, isEmpty);
      server.on = false;
      expect(await stageFor(_Phone(server)), VaultStage.closed);
    });

    testWidgets('a child sees an empty page', (t) async {
      final server = _Server();
      final p = _Phone(server, status: _asRole(FamilyRole.child));
      await t.pumpWidget(
        ProviderScope(
          overrides: p.overrides,
          child: const MaterialApp(home: FamilyVaultScreen()),
        ),
      );
      await t.pump(const Duration(milliseconds: 50));
      expect(find.byType(FilledButton), findsNothing);
      expect(find.byType(TextField), findsNothing);
      expect(server.calls, 0);
    });

    testWidgets(
      'edit dialog enables save while typing and disables when empty',
      (t) async {
        await t.pumpWidget(
          ProviderScope(
            overrides: <Override>[
              familyVaultControllerProvider.overrideWith(_OpenVault.new),
            ],
            child: const MaterialApp(home: FamilyVaultScreen()),
          ),
        );
        await t.pump();
        await t.tap(find.byKey(const Key('vault-add')));
        await t.pumpAndSettle();

        FilledButton saveButton() => t.widget<FilledButton>(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.byType(FilledButton),
          ),
        );
        final fields = find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        );

        expect(saveButton().onPressed, isNull);

        await t.enterText(fields.first, '   ');
        await t.pump();
        expect(saveButton().onPressed, isNull);

        await t.enterText(fields.first, 'Passport');
        await t.pump();
        expect(saveButton().onPressed, isNotNull);

        await t.enterText(fields.first, '');
        await t.pump();
        expect(saveButton().onPressed, isNull);

        await t.enterText(fields.last, 'A123');
        await t.pump();
        expect(saveButton().onPressed, isNotNull);
      },
    );
  });
}

final _wipe = FutureProvider<void>(wipeFamilyVault);

FamilyVaultController _ctl(ProviderContainer c) =>
    c.read(familyVaultControllerProvider.notifier);
