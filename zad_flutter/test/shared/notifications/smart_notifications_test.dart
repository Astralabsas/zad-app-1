// Renewal reminders are owned by the server (`UNIFY_MAP.md` row 6).
// `generateSmartNotifications` must not write a second local renewal row for
// bills or subscriptions due within three days.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/l10n/app_language.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/budget/application/budget_controller.dart';
import 'package:zad/shared/budget/domain/budget_snapshot.dart';
import 'package:zad/shared/inventory/application/pantry_controller.dart';
import 'package:zad/shared/inventory/data/pantry_learning.dart';
import 'package:zad/shared/inventory/data/restock_cycles.dart';
import 'package:zad/shared/market/application/shown_currency.dart';
import 'package:zad/shared/notifications/application/smart_notifications.dart';
import 'package:zad/shared/notifications/domain/app_notification.dart';
import 'package:zad/shared/subscriptions/application/subscriptions_controller.dart';
import 'package:zad/shared/subscriptions/domain/subscription.dart';

import '../../support/quiet_household.dart';

class _FakeBudget extends BudgetController {
  new(this._snapshot);

  final BudgetSnapshot? _snapshot;

  @override
  BudgetView build() => BudgetView(snapshot: _snapshot);
}

class _FakeSubscriptions extends SubscriptionsController {
  new(this._items, this._today);

  final List<Subscription> _items;
  final DateTime _today;

  @override
  SubscriptionsView build() => SubscriptionsView(items: _items, today: _today);
}

class _FakePantryLearning extends PantryLearning {
  @override
  Future<List<PantryLearningRow>> build() async => const <PantryLearningRow>[];
}

Future<({SupabaseClient client, List<Map<String, dynamic>> inserted})>
_recordingClient() async {
  final inserted = <Map<String, dynamic>>[];
  final client = SupabaseClient(
    'http://localhost',
    'key',
    authOptions: const AuthClientOptions(autoRefreshToken: false),
    httpClient: MockClient((request) async {
      if (request.method == 'POST' &&
          request.url.path.endsWith('/app_notifications')) {
        final decoded = jsonDecode(request.body);
        if (decoded is Map<String, dynamic>) {
          inserted.add(decoded);
        } else if (decoded is List) {
          for (final row in decoded) {
            if (row is Map<String, dynamic>) inserted.add(row);
          }
        }
        return http.Response(
          '[]',
          201,
          headers: <String, String>{'content-type': 'application/json'},
          request: request,
        );
      }
      return http.Response(
        '[]',
        200,
        headers: <String, String>{'content-type': 'application/json'},
        request: request,
      );
    }),
  );
  String part(Object o) =>
      base64Url.encode(utf8.encode(jsonEncode(o))).replaceAll('=', '');
  final token =
      '${part(<String, String>{'alg': 'HS256'})}.'
      '${part(<String, Object>{'exp': 4102444800, 'sub': 'u1'})}.x';
  await client.auth.recoverSession(
    jsonEncode(<String, dynamic>{
      'access_token': token,
      'refresh_token': 'r',
      'token_type': 'bearer',
      'user': <String, dynamic>{
        'id': 'u1',
        'aud': 'authenticated',
        'created_at': '2026-01-01T00:00:00Z',
        'app_metadata': <String, dynamic>{},
        'user_metadata': <String, dynamic>{},
      },
    }),
  );
  return (client: client, inserted: inserted);
}

void main() {
  late Directory dir;
  late ZadLocalStore store;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('zad_smart_notif');
    Hive.init(dir.path);
    store = await ZadLocalStore.open();
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    await dir.delete(recursive: true);
  });

  final now = DateTime.utc(2026, 9, 21, 12);
  final today = DateTime.utc(2026, 9, 21);

  final dueSoon = <Subscription>[
    const Subscription(
      id: 'sub-today',
      userId: 'u1',
      title: 'Netflix',
      amount: 200,
      renewalDate: '2026-09-21',
    ),
    const Subscription(
      id: 'bill-tomorrow',
      userId: 'u1',
      title: 'Electricity',
      amount: 450,
      renewalDate: '2026-09-22',
      type: SubscriptionType.utility,
    ),
    const Subscription(
      id: 'rent-3days',
      userId: 'u1',
      title: 'Rent',
      amount: 5000,
      renewalDate: '2026-09-24',
      type: SubscriptionType.rent,
    ),
  ];

  Future<({int written, List<Map<String, dynamic>> inserted})> runSmart({
    BudgetSnapshot? budget,
  }) async {
    final rec = await _recordingClient();
    final runProvider = FutureProvider<int>(
      (ref) => generateSmartNotifications(ref, const <AppNotification>[]),
    );
    final container = ProviderContainer(
      overrides: [
        supabaseClientProvider.overrideWithValue(rec.client),
        localStoreProvider.overrideWithValue(store),
        zadL10nProvider.overrideWithValue(zadL10nArabic),
        shownCurrencyProvider.overrideWithValue('EGP'),
        nowProvider.overrideWithValue(() => now),
        budgetControllerProvider.overrideWith(() => _FakeBudget(budget)),
        subscriptionsControllerProvider.overrideWith(
          () => _FakeSubscriptions(dueSoon, today),
        ),
        pantryControllerProvider.overrideWith(QuietPantry.new),
        itemCyclesProvider.overrideWith((ref) async => null),
        pantryLearningProvider.overrideWith(_FakePantryLearning.new),
        checkInCandidatesProvider.overrideWithValue(const <CheckInCandidate>[]),
      ],
    );
    addTearDown(container.dispose);
    final written = await container.read(runProvider.future);
    return (written: written, inserted: rec.inserted);
  }

  test('does not write local renewal reminders for due subscriptions or bills',
      () async {
    final result = await runSmart();
    expect(result.written, 0);
    expect(result.inserted, isEmpty);
  });

  test('still writes budget alerts while skipping renewal reminders', () async {
    final budget = BudgetSnapshot(
      userId: 'u1',
      currency: 'EGP',
      timeZone: 'Africa/Cairo',
      spent: 900,
      income: 0,
      committed: 0,
      daysLeft: 10,
      cycleLengthDays: 30,
      threat: BudgetThreat.danger,
      unverifiedCount: 0,
      computedAt: now,
      remaining: 100,
      openingBalance: 1000,
      limitConfirmed: true,
      cycleStart: DateTime.utc(2026, 9),
      cycleEnd: DateTime.utc(2026, 10),
    );
    final result = await runSmart(budget: budget);
    expect(result.written, 1);
    expect(result.inserted, hasLength(1));
    expect(result.inserted.single['source'], 'budget');
  });
}
