import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/features/appointments/data/booking_guard.dart';
import 'package:zad/features/bank/data/bank_remote.dart';
import 'package:zad/features/home/data/rescue_plan_remote.dart';
import 'package:zad/shared/chat/data/agent_remote.dart';
import 'package:zad/shared/chat/data/zad_explain.dart';
import 'package:zad/shared/nearby/domain/nearby.dart';
import 'package:zad/shared/places/data/place_server.dart';
import 'package:zad/shared/quota/domain/server_refusal.dart';

/// The phones keep the app they have when the server is deployed or rolled
/// back, so the app must live with both labels a brain reply can carry. The
/// real Supabase library reads every reply here.
void main() {
  SupabaseClient server(
    String body, {
    required bool labelled,
    int status = 200,
  }) {
    final client = SupabaseClient(
      'http://localhost',
      'key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient(
        (_) async => http.Response(
          body,
          status,
          headers: <String, String>{
            'content-type': labelled
                ? 'application/json'
                : 'text/plain;charset=UTF-8',
          },
        ),
      ),
    );
    addTearDown(client.dispose);
    return client;
  }

  Future<List<String>?> booking(SupabaseClient c) => SupabaseBookingGuard(c)
      .check(
        recurrence: 'none',
        title: 'x',
        kind: 'other',
        startsAt: DateTime(2027),
      );

  const conflict = '{"ok":true,"conflicts":[{"say":"busy"}]}';
  const status = '{"status":"saved"}';
  const text = '{"ok":true,"text":"because"}';
  const arrival = '{"ok":true,"title":"Milk","body":"You are out"}';
  const done = '{"ok":true,"summary":"Saved"}';
  const refusal = '{"error":"no_text_attempts","message":"Tomorrow"}';

  test('a labelled reply reaches the screens', () async {
    expect(await booking(server(conflict, labelled: true)), <String>['busy']);
    expect(
      await SupabaseBankRemote(server(status, labelled: true))
          .ingestNotification(const <String, dynamic>{}),
      'saved',
    );
    expect(
      await explainWithZad(
        server(text, labelled: true),
        ZadExplainTopic.debtPlan,
        'x',
      ),
      'because',
    );
    expect(
      (await SupabasePlaceServer(
        server(arrival, labelled: true),
      ).storeArrival(name: 'x', kind: StoreKind.values.first))?.title,
      'Milk',
    );
    final confirmed = await SupabaseAgentRemote(server(done, labelled: true))
        .confirm(tool: 'x', input: const <String, dynamic>{});
    expect((confirmed.ok, confirmed.summary), (true, 'Saved'));
  });

  test(
    'an unlabelled reply shows nothing, and only a confirm says so',
    () async {
      expect(await booking(server(conflict, labelled: false)), isNull);
      expect(
        await SupabaseBankRemote(server(status, labelled: false))
            .ingestNotification(const <String, dynamic>{}),
        isNull,
      );
      expect(
        await explainWithZad(
          server(text, labelled: false),
          ZadExplainTopic.debtPlan,
          'x',
        ),
        isNull,
      );
      expect(
        await SupabasePlaceServer(server(arrival, labelled: false))
            .storeArrival(name: 'x', kind: StoreKind.values.first),
        isNull,
      );
      expect(RescuePlan.tryParse('{"ok":true}'), isNull);
      await expectLater(
        SupabaseAgentRemote(server(done, labelled: false))
            .confirm(tool: 'x', input: const <String, dynamic>{}),
        throwsStateError,
      );
    },
  );

  test('a refusal keeps its words under both labels', () async {
    for (final labelled in <bool>[true, false]) {
      Object? error;
      try {
        await SupabaseBankRemote(
          server(refusal, labelled: labelled, status: 402),
        ).ingestNotification(const <String, dynamic>{});
      } on Object catch (e) {
        error = e;
      }
      expect(serverRefusal(error)?.message, 'Tomorrow', reason: '$labelled');
    }
  });
}
