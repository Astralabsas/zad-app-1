// A life event's card is decided on the server (`life_event_decide`): yes books
// the appointment. It must not become a generic chat event, and a call that
// fails keeps the card.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/data/sync/outbox.dart';
import 'package:zad/shared/insights/application/insights_controller.dart';
import 'package:zad/shared/insights/data/insights_repository.dart';
import 'package:zad/shared/insights/domain/insight.dart';

class _Repo extends Fake implements InsightsRepository {
  final List<String> acted = <String>[];

  @override
  List<ZadInsight> cached() => const <ZadInsight>[];

  @override
  Future<List<ZadInsight>> refresh() async => const <ZadInsight>[];

  @override
  Future<void> markActed(ZadInsight insight) async => acted.add(insight.id);
}

class _Outbox extends Fake implements Outbox {
  @override
  Future<OutboxFlushReport> flush() => Future<OutboxFlushReport>.error('off');
}

const ZadInsight _card = ZadInsight(
  id: 'q',
  title: 'موعد أسنان',
  body: 'أسجّله وأفكرك؟',
  kind: 'question',
  actionType: 'yes_no',
  aboutItem: 'life_event:123e4567-e89b-12d3-a456-426614174000',
);

void main() {
  late List<Map<String, dynamic>> sent;
  late _Repo repo;

  ProviderContainer container(int status, {String? body}) {
    sent = <Map<String, dynamic>>[];
    repo = _Repo();
    final client = SupabaseClient(
      'http://localhost',
      'key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((request) async {
        sent.add(jsonDecode(request.body) as Map<String, dynamic>);
        return http.Response(
          body ?? '{"ok":${status == 200}}',
          status,
          headers: {HttpHeaders.contentTypeHeader: 'application/json'},
          request: request,
        );
      }),
    );
    final c = ProviderContainer(
      overrides: [
        supabaseClientProvider.overrideWithValue(client),
        insightsRepositoryProvider.overrideWithValue(repo),
        outboxProvider.overrideWithValue(_Outbox()),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  test('yes goes to life_event_decide and nothing else', () async {
    final c = container(200);
    await c.read(insightsControllerProvider.notifier).answer(_card, kYesAnswer);

    final decisions = sent.where((b) => b['action'] == 'life_event_decide');
    expect(decisions.single, <String, dynamic>{
      'action': 'life_event_decide',
      'life_event_id': '123e4567-e89b-12d3-a456-426614174000',
      'yes': true,
      'ask_conflict': true,
    });
    expect(sent.where((b) => b['trigger'] == 'event'), isEmpty);
    expect(repo.acted, <String>['q']);
  });

  test('a failed decision throws and leaves the card pending', () async {
    final c = container(500);
    await expectLater(
      c.read(insightsControllerProvider.notifier).answer(_card, 'no'),
      throwsA(isA<FunctionException>()),
    );
    expect(sent.single['yes'], false);
    expect(repo.acted, isEmpty);
  });

  test(
    'a clash is returned as its lines and books nothing; book anyway confirms',
    () async {
      final c = container(
        200,
        body: '{"ok":false,"status":"conflict","say":["عندك دكتور الساعة ٥"]}',
      );
      final ctl = c.read(insightsControllerProvider.notifier);
      expect(await ctl.answer(_card, kYesAnswer), <String>[
        'عندك دكتور الساعة ٥',
      ]);
      expect(repo.acted, isEmpty);
      expect(sent.single['ask_conflict'], true);
      expect(sent.single.containsKey('confirm_conflict'), false);

      await ctl.answer(_card, kYesAnswer, confirmConflict: true);
      expect(sent.last['confirm_conflict'], true);
    },
  );
}
