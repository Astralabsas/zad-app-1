// The trip card on home: tapping it opens the trip budget dialog, and saving
// a positive amount sends that exact amount to `zad_trip_budget_set`. An
// empty or zero amount sends nothing.

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/core/data/local/boxes.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';
import 'package:zad/features/home/presentation/travel_banner.dart'
    show serverTravelCountryProvider;
import 'package:zad/features/home/presentation/trip_card.dart';
import 'package:zad/shared/transactions/application/transactions_controller.dart';

import '../../../support/tap_app.dart';

final ZadL10n _l = lookupZadL10n(const Locale('ar'));

/// Records each request and answers 200 with `{}`. A `MockClient` answer has
/// no request attached, which PostgREST's response handling trips over.
class _Recorder extends http.BaseClient {
  new(this.requests);

  final List<http.Request> requests;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requests.add(request as http.Request);
    return http.StreamedResponse(
      Stream.value(utf8.encode('{}')),
      200,
      request: request,
      headers: <String, String>{'content-type': 'application/json'},
    );
  }
}

/// No transactions, so the trip spends nothing and the card shows.
class _QuietTx extends TransactionsController {
  @override
  TransactionsView build() => const TransactionsView();
}

void main() {
  late List<http.Request> requests;
  late List<Override> overrides;

  setUp(() async {
    requests = <http.Request>[];
    Hive.init('unused');
    Future<Box<String>> open(String name) =>
        Hive.openBox<String>(name, bytes: Uint8List(0));
    final documents = await open('documents');
    // The home currency the card compares against.
    await documents.put(
      'account_settings',
      jsonEncode(<String, dynamic>{'country': 'EG', 'currency': 'EGP'}),
    );
    final store = ZadLocalStore(
      outbox: await open('outbox'),
      transactions: await open('transactions'),
      documents: documents,
      chat: await open('chat'),
      inventory: await open('inventory'),
      shopping: await open('shopping'),
      pharmacy: await open('pharmacy'),
      subscriptions: await open('subscriptions'),
      device: await open('device'),
    );
    // Every request the card makes is recorded, and answered with `{}`.
    final client = SupabaseClient(
      'http://localhost',
      'anon',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: _Recorder(requests),
    );
    overrides = <Override>[
      localStoreProvider.overrideWithValue(store),
      supabaseClientProvider.overrideWithValue(client),
      serverTravelCountryProvider.overrideWith((ref) async => 'SA'),
      tripSinceProvider.overrideWith((ref) async => DateTime(2027)),
      tripBudgetProvider.overrideWith((ref) async => null),
      transactionsControllerProvider.overrideWith(_QuietTx.new),
    ];
  });

  tearDown(() async {
    await Hive.close();
  });

  Future<void> saveBudget(WidgetTester tester, String amount) async {
    await tester.tap(find.byType(InkWell));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), amount);
    await tester.tap(find.widgetWithText(TextButton, _l.tripBudgetSave));
    await tester.pumpAndSettle();
  }

  testWidgets('the card opens the budget dialog, and saving sends the amount', (
    tester,
  ) async {
    await pumpTapApp(
      tester,
      const Scaffold(body: TripCardSlot()),
      overrides: overrides,
    );
    await saveBudget(tester, '1500');

    expect(find.byType(AlertDialog), findsNothing);
    expect(
      requests.single.url.path,
      endsWith('/rest/v1/rpc/zad_trip_budget_set'),
    );
    expect(jsonDecode(requests.single.body), <String, dynamic>{
      'p_amount': 1500,
    });
  });

  testWidgets('an empty or zero budget is not sent', (tester) async {
    await pumpTapApp(
      tester,
      const Scaffold(body: TripCardSlot()),
      overrides: overrides,
    );
    await saveBudget(tester, '0');

    expect(find.byType(AlertDialog), findsNothing);
    expect(requests, isEmpty);
  });
}
