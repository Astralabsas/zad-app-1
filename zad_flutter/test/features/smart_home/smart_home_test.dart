import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:zad/app/wiring/account_scope_wiring.dart';
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/generated/zad_views.g.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/household/presentation/household_screen.dart';
import 'package:zad/features/smart_home/application/smart_home_controller.dart';
import 'package:zad/features/smart_home/data/ha_client.dart';
import 'package:zad/features/smart_home/presentation/smart_home_view.dart';
import 'package:zad/shared/bank/data/device_send_key.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/data/family_repository.dart';
import 'package:zad/shared/family/domain/family.dart';
import 'package:zad/shared/inventory/application/pantry_controller.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/navigation/destinations.dart';
import 'package:zad/shared/navigation/zad_slots.dart';
import 'package:zad/shared/session/account_scope.dart';
import 'package:zad/shared/worlds/application/world_views.dart';
import 'package:zad/shared/worlds/world_tabs.dart';

import '../../support/quiet_household.dart';

class _Vault implements DeviceKeyVault {
  final Map<String, String> data = <String, String>{};
  @override
  Future<String?> read(String key) async => data[key];
  @override
  Future<void> write(String key, String value) async => data[key] = value;
  @override
  Future<void> delete(String key) async => data.remove(key);
}

class _Kids extends KidsModeController {
  @override
  KidsModeState build() => (manual: false, pinUnlocked: false);
}

class _Family extends FamilyController {
  new(this.role);
  final FamilyRole role;
  @override
  FamilyView build() => FamilyView(
    status: InFamily(
      Family(
        id: 'f',
        inviteCode: 'X',
        members: <FamilyMember>[
          FamilyMember(id: 'm', userId: 'me', role: role, alias: 'أنا'),
        ],
      ),
    ),
    userId: 'me',
  );
  @override
  Future<void> refresh() async {}
}

Map<String, Object?> _e(
  String id,
  String state, [
  Map<String, Object?> attrs = const <String, Object?>{},
]) => <String, Object?>{
  'entity_id': id,
  'state': state,
  'attributes': <String, Object?>{'friendly_name': id, ...attrs},
};

/// A Home Assistant that answers [states] and records every call.
class _Ha {
  new(this.states, {this.afterCall});
  List<Map<String, Object?>> states;
  final String token = 'tok';
  final void Function(String path, Map<String, Object?> body)? afterCall;
  final List<String> posts = <String>[];
  final List<String> auth = <String>[];

  http.Client get client => MockClient((req) async {
    auth.add(req.headers['Authorization'] ?? '');
    if (req.headers['Authorization'] != 'Bearer $token') {
      return http.Response('', 401);
    }
    if (req.method == 'POST') {
      posts.add(req.url.path);
      afterCall?.call(
        req.url.path,
        jsonDecode(req.body) as Map<String, Object?>,
      );
      return http.Response('[]', 200);
    }
    if (req.url.path == '/api/') {
      return http.Response('{"message":"API running."}', 200);
    }
    return http.Response(jsonEncode(states), 200);
  });
}

ProviderContainer _container(
  http.Client client,
  _Vault vault, {
  FamilyRole role = FamilyRole.member,
}) {
  final c = ProviderContainer(
    overrides: <Override>[
      haHttpClientProvider.overrideWithValue(client),
      haCredentialStoreProvider.overrideWithValue(HaCredentialStore(vault)),
      haConfirmDelayProvider.overrideWithValue(Duration.zero),
      familyControllerProvider.overrideWith(() => _Family(role)),
      kidsModeProvider.overrideWith(_Kids.new),
    ],
  );
  addTearDown(c.dispose);
  return c;
}

Future<ZadLocalStore> _memoryBox() async {
  Hive.init('unused');
  final b = await Hive.openBox<String>('any', bytes: Uint8List(0));
  addTearDown(Hive.close);
  return ZadLocalStore(
    outbox: b,
    transactions: b,
    documents: b,
    chat: b,
    inventory: b,
    shopping: b,
    pharmacy: b,
    subscriptions: b,
    device: b,
  );
}

Future<void> _boot(ProviderContainer c) async {
  c.read(smartHomeControllerProvider);
  await _settle();
}

Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 10));

void main() {
  group('controller', () {
    test(
      'connect: tests GET /api/, saves, lists only the six domains',
      () async {
        final ha = _Ha(<Map<String, Object?>>[
          _e('light.a', 'on'),
          _e('sensor.t', '20'),
          _e('camera.c', 'idle'),
          _e('script.s', 'off'),
          _e('lock.door', 'locked'),
          _e('climate.ac', 'cool', <String, Object?>{'temperature': 24}),
        ]);
        final vault = _Vault();
        final c = _container(ha.client, vault);
        await _boot(c);
        expect(c.read(smartHomeControllerProvider).phase, HaPhase.notConnected);

        await c
            .read(smartHomeControllerProvider.notifier)
            .connect('http://192.168.1.5:8123', 'tok');
        final s = c.read(smartHomeControllerProvider);
        expect(s.phase, HaPhase.ready);
        expect(s.devices.map((d) => d.id), <String>[
          'climate.ac',
          'light.a',
          'lock.door',
        ]);
        expect(vault.data.length, 2);
      },
    );

    test('a refused address is never contacted or saved', () async {
      final ha = _Ha(<Map<String, Object?>>[]);
      final vault = _Vault();
      final c = _container(ha.client, vault);
      await c
          .read(smartHomeControllerProvider.notifier)
          .connect('http://example.com', 'tok');
      expect(
        c.read(smartHomeControllerProvider).formError,
        HaFormError.address,
      );
      expect(ha.auth, isEmpty);
      expect(vault.data, isEmpty);
    });

    test('401 shows the wrong-token error and saves nothing', () async {
      final ha = _Ha(<Map<String, Object?>>[]);
      final vault = _Vault();
      final c = _container(ha.client, vault);
      await c
          .read(smartHomeControllerProvider.notifier)
          .connect('https://ha.example.com', 'wrong');
      expect(c.read(smartHomeControllerProvider).formError, HaFormError.token);
      expect(vault.data, isEmpty);
    });

    test('no answer shows unreachable and saves nothing', () async {
      final vault = _Vault();
      final c = _container(
        MockClient((_) async => throw http.ClientException('x')),
        vault,
      );
      await c
          .read(smartHomeControllerProvider.notifier)
          .connect('http://192.168.1.5:8123', 'tok');
      expect(
        c.read(smartHomeControllerProvider).formError,
        HaFormError.unreachable,
      );
      expect(vault.data, isEmpty);
    });

    test('a saved connection that cannot be reached away from home', () async {
      final vault = _Vault();
      await HaCredentialStore(vault)
          .save(Uri.parse('http://192.168.1.5:8123'), 'tok');
      final c = _container(
        MockClient((_) async => throw http.ClientException('x')),
        vault,
      );
      await _boot(c);
      expect(c.read(smartHomeControllerProvider).phase, HaPhase.unreachable);
    });

    test('a command the device did not follow is not shown as done', () async {
      final ha = _Ha(<Map<String, Object?>>[_e('light.a', 'off')]);
      final vault = _Vault();
      await HaCredentialStore(vault)
          .save(Uri.parse('http://192.168.1.5:8123'), 'tok');
      final c = _container(ha.client, vault);
      await _boot(c);
      final light = c.read(smartHomeControllerProvider).devices.single;
      await c.read(smartHomeControllerProvider.notifier).setOn(light, on: true);
      final s = c.read(smartHomeControllerProvider);
      expect(ha.posts, <String>['/api/services/light/turn_on']);
      expect(s.devices.single.isOn, isFalse);
      expect(s.notConfirmed, 'light.a');
    });

    test(
      'a command the device followed is confirmed from the real state',
      () async {
        late _Ha ha;
        ha = _Ha(
          <Map<String, Object?>>[_e('light.a', 'off')],
          afterCall: (_, _) =>
              ha.states = <Map<String, Object?>>[_e('light.a', 'on')],
        );
        final vault = _Vault();
        await HaCredentialStore(vault)
            .save(Uri.parse('http://192.168.1.5:8123'), 'tok');
        final c = _container(ha.client, vault);
        await _boot(c);
        await c
            .read(smartHomeControllerProvider.notifier)
            .setOn(
              c.read(smartHomeControllerProvider).devices.single,
              on: true,
            );
        final s = c.read(smartHomeControllerProvider);
        expect(s.devices.single.isOn, isTrue);
        expect(s.notConfirmed, isNull);
      },
    );

    test('sign-out wipes the address and the token', () async {
      final vault = _Vault();
      final store = HaCredentialStore(vault);
      await store.save(Uri.parse('http://192.168.1.5:8123'), 'tok');
      expect(await store.read(), isNotNull);
      await store.clear();
      expect(vault.data, isEmpty);
      expect(await store.read(), isNull);
    });
  });

  test('the real sign-out hook wipes the token', () async {
    final vault = _Vault();
    await HaCredentialStore(vault)
        .save(Uri.parse('http://192.168.1.5:8123'), 'tok');
    final box = await _memoryBox();
    final ref = Provider<Ref>((ref) => ref);
    final c = ProviderContainer(
      overrides: <Override>[
        haCredentialStoreProvider.overrideWithValue(HaCredentialStore(vault)),
        localStoreProvider.overrideWithValue(box),
      ],
    );
    addTearDown(c.dispose);
    wireAccountScope();
    await AccountScope.afterSignOut(c.read(ref));
    expect(vault.data, isEmpty);
  });

  group('screen', () {
    Future<void> pump(
      WidgetTester tester,
      ProviderContainer c, {
      Widget home = const Scaffold(body: SmartHomeView()),
    }) async {
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: MaterialApp(
            theme: ZadTheme.light(),
            locale: const Locale('ar'),
            supportedLocales: ZadL10n.supportedLocales,
            localizationsDelegates: ZadL10n.localizationsDelegates,
            // The scene loops for ever; reduced motion lets pumpAndSettle end.
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: child!,
            ),
            home: home,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));
    }

    Future<(_Ha, ProviderContainer)> saved(
      List<Map<String, Object?>> states, {
      FamilyRole role = FamilyRole.member,
    }) async {
      final ha = _Ha(states);
      final vault = _Vault();
      await HaCredentialStore(vault)
          .save(Uri.parse('http://192.168.1.5:8123'), 'tok');
      return (ha, _container(ha.client, vault, role: role));
    }

    testWidgets('lock asks first; Cancel sends nothing; Confirm sends', (
      tester,
    ) async {
      final (ha, c) = await saved(<Map<String, Object?>>[
        _e('lock.door', 'locked'),
      ]);
      await pump(tester, c);
      await tester.tap(find.widgetWithText(FilledButton, 'افتح القفل'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.tap(find.text('إلغاء'));
      await tester.pumpAndSettle();
      expect(ha.posts, isEmpty);

      await tester.tap(find.widgetWithText(FilledButton, 'افتح القفل'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('تأكيد'));
      await tester.pumpAndSettle();
      expect(ha.posts, <String>['/api/services/lock/unlock']);
    });

    testWidgets('a cover action also asks first', (tester) async {
      final (ha, c) = await saved(<Map<String, Object?>>[
        _e('cover.g', 'closed'),
      ]);
      await pump(tester, c);
      await tester.tap(find.widgetWithText(FilledButton, 'افتح'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.tap(find.text('إلغاء'));
      await tester.pumpAndSettle();
      expect(ha.posts, isEmpty);
    });

    testWidgets('a light toggles straight away', (tester) async {
      final (ha, c) = await saved(<Map<String, Object?>>[_e('light.a', 'off')]);
      await pump(tester, c);
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(ha.posts, <String>['/api/services/light/turn_on']);
    });

    testWidgets('a child sees nothing and nothing is read or sent', (
      tester,
    ) async {
      final (ha, c) = await saved(<Map<String, Object?>>[
        _e('light.a', 'on'),
      ], role: FamilyRole.child);
      await pump(tester, c);
      expect(find.byType(Switch), findsNothing);
      expect(find.text('light.a'), findsNothing);
      expect(ha.auth, isEmpty);
    });

    for (final role in <FamilyRole>[FamilyRole.member, FamilyRole.child]) {
      testWidgets('the household chip for $role', (tester) async {
        tester.view
          ..physicalSize = const Size(400, 700)
          ..devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        const body = SizedBox.expand();
        ZadSlots.pantryView = ({shortagesFirst = false}) => body;
        ZadSlots.shoppingListView = () => body;
        ZadSlots.pharmacyView = () => body;
        ZadSlots.smartHomeView = () => const Text('devices-body');
        final c = ProviderContainer(
          overrides: <Override>[
            ...quietOrbOverrides,
            houseViewProvider.overrideWith(
              (ref) async => const ZadHouseView(
                lowStock: ViewNumber(value: 1, source: 'zad_inventory'),
                expiring7d: ViewNumber(value: 1, source: 'zad_inventory'),
                nextAppointment: ViewNextAppointment(
                  title: 't',
                  startsAt: null,
                ),
              ),
            ),
            pantryControllerProvider.overrideWith(QuietPantry.new),
            familyControllerProvider.overrideWith(() => _Family(role)),
            kidsModeProvider.overrideWith(_Kids.new),
          ],
        );
        addTearDown(c.dispose);
        await pump(tester, c, home: const HouseholdScreen(embedded: true));
        await tester.pump(const Duration(milliseconds: 600));
        final chip = find.widgetWithText(ZadWorldTab, 'الأجهزة');
        if (role == FamilyRole.child) {
          expect(chip, findsNothing);
          return;
        }
        expect(chip, findsOneWidget);
        await tester.ensureVisible(chip);
        await tester.tap(chip);
        await tester.pump(const Duration(milliseconds: 600));
        expect(find.text('devices-body'), findsOneWidget);
        expect(HouseholdSection.devices.index, 4);
      });
    }
  });
}
