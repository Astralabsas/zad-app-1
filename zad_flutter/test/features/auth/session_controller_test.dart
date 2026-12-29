// Who is signed in, and what a sign-out is obliged to leave behind.
//
// The claim that matters here is a privacy one: after a sign-out, nothing of
// the previous account is readable on the device — including when the sign-out
// call itself failed, because gotrue has already dropped the session by then.

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/data/sync/outbox.dart';
import 'package:zad/core/data/sync/outbox_entry.dart';
import 'package:zad/core/data/sync/outbox_runner.dart';
import 'package:zad/features/alerts/data/push_registrar.dart';
import 'package:zad/features/bank/presentation/app_choice_screen.dart';
import 'package:zad/features/brain/application/agent_actions_controller.dart';
import 'package:zad/features/brain/application/brain_health_controller.dart';
import 'package:zad/features/brain/application/knowledge_map_controller.dart';
import 'package:zad/features/brain/domain/agent_action.dart';
import 'package:zad/features/brain/domain/knowledge_map.dart';
import 'package:zad/features/smart_home/application/smart_home_controller.dart';
import 'package:zad/features/smart_home/data/ha_client.dart';
import 'package:zad/shared/alerts/data/push_platform.dart';
import 'package:zad/shared/auth/application/session_controller.dart';
import 'package:zad/shared/auth/data/auth_gateway.dart';
import 'package:zad/shared/auth/domain/auth_failure.dart';
import 'package:zad/shared/bank/data/device_send_key.dart';
import 'package:zad/shared/bank/data/notification_drain.dart';
import 'package:zad/shared/brain/application/memory_controller.dart';
import 'package:zad/shared/brain/data/memory_repository.dart';
import 'package:zad_bank_listener/zad_bank_listener.dart';

class _FakeGateway implements AuthGateway {
  new(this.userId);

  String? userId;
  AuthFailure? signOutFails;
  int signOuts = 0;
  final StreamController<String?> ids = StreamController<String?>.broadcast();

  @override
  String? get currentUserId => userId;

  @override
  Stream<String?> get userIdChanges => ids.stream;

  @override
  Future<void> signOut() async {
    signOuts++;
    // Mirrors gotrue: the local session is gone before the server is told, so
    // a throw here still means "signed out on this device".
    userId = null;
    if (signOutFails case final failure?) throw failure;
  }

  @override
  Future<void> signIn({required String email, required String password}) async {
    userId = 'user-2';
  }

  @override
  Future<SignUpOutcome> signUp({
    required String email,
    required String password,
    required String name,
    String? country,
    String? currency,
  }) async => SignUpOutcome.signedIn;

  @override
  Future<void> sendPasswordReset(String email) async {}
}

void main() {
  late Box<String> documents;
  late Box<String> chatBox;
  late Box<String> transactions;
  late Box<String> outboxBox;
  late ZadLocalStore store;
  late _FakeGateway gateway;
  late ProviderContainer container;
  late StreamController<SyncTrigger> triggers;
  late OutboxRunner runner;

  setUp(() async {
    Hive.init('unused');
    documents = await Hive.openBox<String>('documents', bytes: Uint8List(0));
    transactions = await Hive.openBox<String>(
      'transactions',
      bytes: Uint8List(0),
    );
    outboxBox = await Hive.openBox<String>('outbox', bytes: Uint8List(0));
    chatBox = await Hive.openBox<String>('chat', bytes: Uint8List(0));
    store = ZadLocalStore(
      outbox: outboxBox,
      transactions: transactions,
      documents: documents,
      chat: chatBox,
      inventory: chatBox,
      shopping: chatBox,
      pharmacy: chatBox,
      subscriptions: chatBox,
      device: chatBox,
    );

    await documents.put('budget_state', jsonEncode(<String, String>{'a': 'b'}));
    await transactions.put('txn-1', jsonEncode(<String, String>{'a': 'b'}));

    gateway = _FakeGateway('user-1');
    triggers = StreamController<SyncTrigger>.broadcast();
    container = ProviderContainer(
      overrides: [
        localStoreProvider.overrideWithValue(store),
        authGatewayProvider.overrideWithValue(gateway),
        // The real provider builds AppSyncTriggers, which subscribes to
        // connectivity_plus over a platform channel that no unit test has.
        outboxRunnerProvider.overrideWith((ref) {
          runner = OutboxRunner(
            outbox: ref.watch(outboxProvider),
            triggers: triggers.stream,
          );
          ref.onDispose(runner.dispose);
          return runner;
        }),
      ],
    );
  });

  tearDown(() async {
    container.dispose();
    await triggers.close();
    await gateway.ids.close();
    // close, not deleteFromDisk: a memory box has no disk.
    await Hive.close();
  });

  test('the id is known on the first read, with nothing awaited', () {
    // No pump, no await: the gate must be able to decide on frame one, and a
    // StreamProvider here would have opened on AsyncLoading instead.
    expect(container.read(sessionControllerProvider), 'user-1');
  });

  test('nobody signed in reads as null', () {
    final empty = ProviderContainer(
      overrides: [
        localStoreProvider.overrideWithValue(store),
        authGatewayProvider.overrideWithValue(_FakeGateway(null)),
      ],
    );
    addTearDown(empty.dispose);

    expect(empty.read(sessionControllerProvider), isNull);
  });

  test('a session that ends elsewhere reaches the gate', () async {
    expect(container.read(sessionControllerProvider), 'user-1');

    gateway.ids.add(null);
    await Future<void>.delayed(Duration.zero);

    expect(container.read(sessionControllerProvider), isNull);
  });

  test(
    'signing in drains the queue rather than waiting for the next tick',
    () async {
      final signedOut = _FakeGateway(null);
      var sent = 0;
      final counting = Outbox(box: outboxBox, send: (_) async => sent++);

      final empty = ProviderContainer(
        overrides: [
          localStoreProvider.overrideWithValue(store),
          authGatewayProvider.overrideWithValue(signedOut),
          // The real sender dispatches into the repositories, which this test
          // does not build. What is being pinned here is that a flush is asked
          // for at all, so the sender is the simplest one that can answer.
          outboxProvider.overrideWithValue(counting),
          outboxRunnerProvider.overrideWith((ref) {
            final r = OutboxRunner(
              outbox: ref.watch(outboxProvider),
              triggers: const Stream<SyncTrigger>.empty(),
            );
            ref.onDispose(r.dispose);
            return r;
          }),
        ],
      );
      addTearDown(() async {
        empty.dispose();
        await signedOut.ids.close();
      });

      // Build the runner and let its own startup flush finish first, so what
      // this measures is the sign-in and not the runner waking up.
      expect(empty.read(sessionControllerProvider), isNull);
      empty.read(outboxRunnerProvider);
      await pumpEventQueue();

      await counting.enqueue(
        id: 'txn-9',
        kind: OutboxKind.insertTransaction,
        payload: <String, dynamic>{'id': 'txn-9'},
      );
      expect(sent, 0, reason: 'nothing should have gone up while signed out');

      signedOut.ids.add('user-1');
      await pumpEventQueue();

      expect(empty.read(sessionControllerProvider), 'user-1');
      expect(
        sent,
        1,
        reason: 'the backlog moved on sign-in, not thirty seconds later',
      );
      expect(counting.entries(), isEmpty);
    },
  );

  group('signing out', () {
    test('a server that never answers still ends signed out', () async {
      await chatBox.put('push_token', 'token');
      final silent = SupabaseClient(
        'http://localhost',
        'anon',
        authOptions: const AuthClientOptions(
          autoRefreshToken: false,
          authFlowType: AuthFlowType.implicit,
        ),
        httpClient: MockClient((_) => Completer<http.Response>().future),
      );
      final exp = DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600;
      String part(Object o) => base64Url.encode(utf8.encode(jsonEncode(o)));
      await silent.auth.recoverSession(
        jsonEncode(<String, Object>{
          'access_token': '${part({'alg': 'none'})}.${part({'exp': exp})}.x',
          'refresh_token': 'r',
          'token_type': 'bearer',
          'expires_in': 3600,
          'user': <String, Object>{
            'id': 'user-1',
            'aud': 'authenticated',
            'app_metadata': <String, Object>{},
            'user_metadata': <String, Object>{},
            'created_at': '2026-01-01T00:00:00Z',
          },
        }),
      );
      final vault = _Vault()..values['zad_device_send_key'] = 'k';
      final offline = ProviderContainer(
        overrides: [
          localStoreProvider.overrideWithValue(store),
          authGatewayProvider.overrideWithValue(SupabaseAuthGateway(silent)),
          outboxRunnerProvider.overrideWith(
            (ref) => runner = OutboxRunner(
              outbox: ref.watch(outboxProvider),
              triggers: const Stream<SyncTrigger>.empty(),
            ),
          ),
          deviceSendKeyProvider.overrideWithValue(
            DeviceSendKey(
              vault: vault,
              register: (_) async {},
              revoke: (_) => Completer<void>().future,
              now: DateTime.now,
            ),
          ),
        ],
      );
      addTearDown(offline.dispose);
      expect(offline.read(sessionControllerProvider), 'user-1');

      final done = offline.read(sessionControllerProvider.notifier).signOut();
      // While the server is still silent: the cleanup does not wait for it.
      await Future<void>.delayed(const Duration(seconds: 6));
      expect(documents.isEmpty, isTrue);
      expect(vault.values, isEmpty);

      await expectLater(
        done.timeout(const Duration(seconds: 8)),
        throwsA(isA<AuthFailure>()),
      );
      expect(offline.read(sessionControllerProvider), isNull);
    });

    test('a cleanup step that throws stops nothing else', () async {
      await chatBox.put(kAppChoiceAskedKey, 'true');
      final broken = ProviderContainer(
        overrides: [
          localStoreProvider.overrideWithValue(store),
          authGatewayProvider.overrideWithValue(gateway),
          haCredentialStoreProvider.overrideWithValue(_BrokenHaStore()),
        ],
      );
      addTearDown(broken.dispose);

      await broken.read(sessionControllerProvider.notifier).signOut();

      expect(broken.read(sessionControllerProvider), isNull);
      expect(chatBox.get(kAppChoiceAskedKey), isNull);
    });

    test('empties the caches and keeps the unsent writes', () async {
      final outbox = container.read(outboxProvider);
      await outbox.enqueue(
        id: 'txn-9',
        kind: OutboxKind.insertTransaction,
        payload: <String, dynamic>{'id': 'txn-9'},
      );

      await container.read(sessionControllerProvider.notifier).signOut();

      expect(container.read(sessionControllerProvider), isNull);
      expect(documents.isEmpty, isTrue, reason: 'the budget was cached');
      expect(transactions.isEmpty, isTrue, reason: 'the rows were cached');
      expect(
        outbox.entries(),
        hasLength(1),
        reason: 'the customer was told these were saved; they are not a cache',
      );
    });

    test(
      'takes this phone off the account while the session is valid',
      () async {
        final events = <String>[];
        final remote = _TokenRemote(events);
        final platform = _KillablePlatform(events);
        await chatBox.put('push_token', 'token-${'a' * 40}');
        final withPush = ProviderContainer(
          overrides: [
            localStoreProvider.overrideWithValue(store),
            authGatewayProvider.overrideWithValue(_OrderedGateway(events)),
            pushRegistrarProvider.overrideWith(
              (ref) => PushRegistrar(
                device: chatBox,
                remote: () => remote,
                platform: platform,
                outbox: () => ref.read(outboxProvider),
              ),
            ),
            outboxRunnerProvider.overrideWith((ref) {
              final r = OutboxRunner(
                outbox: ref.watch(outboxProvider),
                triggers: const Stream<SyncTrigger>.empty(),
              );
              ref.onDispose(r.dispose);
              return r;
            }),
          ],
        );
        addTearDown(withPush.dispose);

        await withPush.read(sessionControllerProvider.notifier).signOut();

        expect(events, <String>['row deleted', 'token killed', 'signed out']);
      },
    );

    test("drops every brain screen's copy of the last account", () async {
      final builds = <String, int>{};
      final watching = ProviderContainer(
        overrides: [
          localStoreProvider.overrideWithValue(store),
          authGatewayProvider.overrideWithValue(gateway),
          outboxRunnerProvider.overrideWith((ref) {
            final r = OutboxRunner(
              outbox: ref.watch(outboxProvider),
              triggers: const Stream<SyncTrigger>.empty(),
            );
            ref.onDispose(r.dispose);
            return r;
          }),
          agentActionsControllerProvider.overrideWith(
            () => _CountingActions(builds),
          ),
          memoryControllerProvider.overrideWith(() => _CountingMemory(builds)),
          brainHealthControllerProvider.overrideWith(
            () => _CountingHealth(builds),
          ),
          knowledgeMapControllerProvider.overrideWith(
            () => _CountingMap(builds),
          ),
        ],
      );
      addTearDown(watching.dispose);
      void readAll() {
        watching
          ..read(agentActionsControllerProvider)
          ..read(memoryControllerProvider)
          ..read(brainHealthControllerProvider)
          ..read(knowledgeMapControllerProvider);
      }

      readAll();
      await watching.read(sessionControllerProvider.notifier).signOut();
      readAll();

      expect(builds, <String, int>{
        'actions': 2,
        'memory': 2,
        'health': 2,
        'map': 2,
      });
    });

    test(
      'empties the caches even when the call to the server failed',
      () async {
        gateway.signOutFails = const AuthFailure(AuthFailureKind.offline);

        await expectLater(
          container.read(sessionControllerProvider.notifier).signOut(),
          throwsA(isA<AuthFailure>()),
        );

        // The session is gone locally whatever the server heard, so leaving the
        // previous account's figures on screen would be the worst possible
        // reading of this error.
        expect(documents.isEmpty, isTrue);
        expect(transactions.isEmpty, isTrue);
        expect(container.read(sessionControllerProvider), isNull);
      },
    );

    test(
      'counts the unsent writes so the screen can warn before it asks',
      () async {
        final session = container.read(sessionControllerProvider.notifier);
        expect(session.pendingWriteCount, 0);

        await container
            .read(outboxProvider)
            .enqueue(
              id: 'txn-9',
              kind: OutboxKind.insertTransaction,
              payload: <String, dynamic>{'id': 'txn-9'},
            );

        expect(session.pendingWriteCount, 1);
      },
    );
  });

  group('chosen apps across sign-out and sign-in', () {
    Future<(_ChoiceListener, _FakeGateway, ProviderContainer, Box<String>)>
    harness({
      required String userId,
      List<String> initialChosen = const <String>[],
    }) async {
      final deviceBox = await Hive.openBox<String>(
        'device_${DateTime.now().microsecondsSinceEpoch}',
        bytes: Uint8List(0),
      );
      final local = ZadLocalStore(
        outbox: outboxBox,
        transactions: transactions,
        documents: documents,
        chat: chatBox,
        inventory: chatBox,
        shopping: chatBox,
        pharmacy: chatBox,
        subscriptions: chatBox,
        device: deviceBox,
      );
      final listener = _ChoiceListener(List<String>.of(initialChosen));
      final gw = _FakeGateway(userId);
      final c = ProviderContainer(
        overrides: [
          localStoreProvider.overrideWithValue(local),
          authGatewayProvider.overrideWithValue(gw),
          bankListenerProvider.overrideWithValue(listener),
          outboxRunnerProvider.overrideWith((ref) {
            final r = OutboxRunner(
              outbox: ref.watch(outboxProvider),
              triggers: const Stream<SyncTrigger>.empty(),
            );
            ref.onDispose(r.dispose);
            return r;
          }),
        ],
      );
      addTearDown(() async {
        c.dispose();
        await gw.ids.close();
      });
      return (listener, gw, c, deviceBox);
    }

    test('sign-out turns reading off and restores the choice for the same '
        'account', () async {
      final (listener, gw, c, _) = await harness(
        userId: 'user-1',
        initialChosen: const <String>[
          'com.example.bakery',
          'com.example.clinic',
        ],
      );

      expect(c.read(sessionControllerProvider), 'user-1');
      await c.read(sessionControllerProvider.notifier).signOut();
      expect(
        await listener.chosenApps(),
        isEmpty,
        reason: 'reading must be off while signed out',
      );

      gw.userId = 'user-1';
      gw.ids.add('user-1');
      await pumpEventQueue();

      expect(await listener.chosenApps(), <String>[
        'com.example.bakery',
        'com.example.clinic',
      ]);
    });

    test(
      'a different account never sees or inherits the previous choice',
      () async {
        final (listener, gw, c, _) = await harness(
          userId: 'user-1',
          initialChosen: const <String>[
            'com.example.bakery',
            'com.example.clinic',
          ],
        );

        expect(c.read(sessionControllerProvider), 'user-1');
        await c.read(sessionControllerProvider.notifier).signOut();
        expect(await listener.chosenApps(), isEmpty);

        // Account 2 signs in: must start empty.
        gw.userId = 'user-2';
        gw.ids.add('user-2');
        await pumpEventQueue();
        expect(await listener.chosenApps(), isEmpty);

        // Account 2 picks its own app and signs out.
        await listener.setChosenApps(const <String>['com.example.gym']);
        await c.read(sessionControllerProvider.notifier).signOut();
        expect(await listener.chosenApps(), isEmpty);

        // Account 1 signs back in: gets only its own apps back.
        gw.userId = 'user-1';
        gw.ids.add('user-1');
        await pumpEventQueue();
        expect(await listener.chosenApps(), <String>[
          'com.example.bakery',
          'com.example.clinic',
        ]);
      },
    );

    test('a session that ended by itself keeps the choice for its own account '
        'only', () async {
      const chosen = <String>['com.example.bakery'];
      final (listener, gw, c, _) = await harness(
        userId: 'user-1',
        initialChosen: chosen,
      );
      expect(c.read(sessionControllerProvider), 'user-1');
      await pumpEventQueue();

      gw.ids.add(null);
      await pumpEventQueue();
      gw.ids.add('user-1');
      await pumpEventQueue();
      expect(await listener.chosenApps(), chosen);

      gw.ids.add(null);
      await pumpEventQueue();
      gw.ids.add('user-2');
      await pumpEventQueue();
      expect(await listener.chosenApps(), isEmpty);
    });

    test(
      'sign-out with no choice made leaves nothing stale and stays empty',
      () async {
        final (listener, gw, c, deviceBox) = await harness(userId: 'user-1');

        expect(c.read(sessionControllerProvider), 'user-1');
        await c.read(sessionControllerProvider.notifier).signOut();
        expect(await listener.chosenApps(), isEmpty);
        expect(deviceBox.get('app_choice_apps:user-1'), isNull);

        gw.userId = 'user-1';
        gw.ids.add('user-1');
        await pumpEventQueue();
        expect(await listener.chosenApps(), isEmpty);
      },
    );
  });
}

class _ChoiceListener extends ZadBankListener {
  new(this._chosen);

  List<String> _chosen;
  bool child = false;

  @override
  Future<List<String>> chosenApps() async => List<String>.of(_chosen);

  @override
  Future<void> setChosenApps(List<String> packages) async {
    _chosen = List<String>.of(packages);
  }

  @override
  Future<void> setChildAccount({required bool child}) async {
    this.child = child;
  }
}

class _BrokenHaStore implements HaCredentialStore {
  @override
  Future<void> clear() async => throw StateError('keystore');
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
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

class _CountingActions extends AgentActionsController {
  new(this.builds);
  final Map<String, int> builds;
  @override
  AgentActionsView build() {
    builds['actions'] = (builds['actions'] ?? 0) + 1;
    return const AgentActionsView(items: <AgentAction>[]);
  }
}

class _CountingMemory extends MemoryController {
  new(this.builds);
  final Map<String, int> builds;
  @override
  MemoryView build() {
    builds['memory'] = (builds['memory'] ?? 0) + 1;
    return const MemoryView(snapshot: MemorySnapshot());
  }
}

class _CountingHealth extends BrainHealthController {
  new(this.builds);
  final Map<String, int> builds;
  @override
  BrainHealthView build() {
    builds['health'] = (builds['health'] ?? 0) + 1;
    return const BrainHealthView();
  }
}

class _CountingMap extends KnowledgeMapController {
  new(this.builds);
  final Map<String, int> builds;
  @override
  KnowledgeMapView build() {
    builds['map'] = (builds['map'] ?? 0) + 1;
    return KnowledgeMapView(map: buildKnowledgeMap(const MapInputs()));
  }
}

class _TokenRemote implements PushTokenRemote {
  new(this.events);
  final List<String> events;
  @override
  Future<Map<String, dynamic>> register(String token) async =>
      <String, dynamic>{'ok': true};
  @override
  Future<void> unregister(String token) async => events.add('row deleted');
}

class _KillablePlatform extends SilentPushPlatform {
  new(this.events);
  final List<String> events;
  @override
  Future<void> deleteToken() async => events.add('token killed');
}

class _OrderedGateway extends _FakeGateway {
  new(this.events) : super('user-1');
  final List<String> events;
  @override
  Future<void> signOut() async {
    events.add('signed out');
    await super.signOut();
  }
}
