import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/core/data/edge_client.dart';

class _MockClient extends Mock implements SupabaseClient;

class _MockFunctions extends Mock implements FunctionsClient;

void main() {
  setUpAll(() => registerFallbackValue(HttpMethod.post));

  late _MockClient client;
  late _MockFunctions functions;

  setUp(() {
    client = _MockClient();
    functions = _MockFunctions();
    when(() => client.functions).thenReturn(functions);
  });

  void stubInvoke() {
    when(
      () => functions.invoke(
        any(),
        body: any(named: 'body'),
        headers: any(named: 'headers'),
        method: any(named: 'method'),
      ),
    ).thenAnswer((_) async => const FunctionResponse(data: 'ok', status: 200));
  }

  test(
    'adds a trace header, unique per call, and passes the rest through',
    () async {
      stubInvoke();
      final body = <String, dynamic>{'action': 'x'};
      await invokeEdge(client, 'zad-brain', body: body, headers: {'a': 'b'});
      await invokeEdge(client, 'zad-brain', body: body, headers: {'a': 'b'});

      final calls = verify(
        () => functions.invoke(
          'zad-brain',
          body: body,
          headers: captureAny(named: 'headers'),
          method: any(named: 'method'),
        ),
      ).captured.cast<Map<String, String>>();
      expect(calls, hasLength(2));
      for (final h in calls) {
        expect(h['a'], 'b');
        expect(h[traceHeader], matches(RegExp(r'^[0-9a-f]{32}$')));
      }
      expect(calls[0][traceHeader], isNot(calls[1][traceHeader]));
    },
  );

  test('keeps the method and returns the response untouched', () async {
    stubInvoke();
    final r = await invokeEdge(
      client,
      'delete-account',
      method: HttpMethod.get,
    );
    expect(r.data, 'ok');
    verify(
      () => functions.invoke(
        'delete-account',
        headers: any(named: 'headers'),
        method: HttpMethod.get,
      ),
    ).called(1);
  });

  test('rethrows the original exception type', () async {
    when(
      () => functions.invoke(
        any(),
        body: any(named: 'body'),
        headers: any(named: 'headers'),
        method: any(named: 'method'),
      ),
    ).thenThrow(const FunctionException(status: 500, details: 'boom'));
    expect(invokeEdge(client, 'zad-brain'), throwsA(isA<FunctionException>()));
  });

  group('text AI quota refusal', () {
    void stubRefusal(Object details, {int status = 402}) {
      when(
        () => functions.invoke(
          any(),
          body: any(named: 'body'),
          headers: any(named: 'headers'),
          method: any(named: 'method'),
        ),
      ).thenThrow(FunctionException(status: status, details: details));
    }

    tearDown(() => onTextAttemptsRefused = null);

    test('a 402 no_text_attempts is announced once and still thrown', () async {
      var heard = 0;
      onTextAttemptsRefused = () => heard++;
      stubRefusal(<String, dynamic>{'error': kNoTextAttempts, 'message': 'x'});
      await expectLater(
        invokeEdge(client, 'zad-core-intelligence'),
        throwsA(isA<FunctionException>()),
      );
      expect(heard, 1);
    });

    test('a string body counts too', () async {
      var heard = 0;
      onTextAttemptsRefused = () => heard++;
      stubRefusal('{"error":"$kNoTextAttempts"}');
      await expectLater(
        invokeEdge(client, 'zad-core-intelligence'),
        throwsA(isA<FunctionException>()),
      );
      expect(heard, 1);
    });

    test('other refusals and other statuses stay quiet', () async {
      var heard = 0;
      onTextAttemptsRefused = () => heard++;
      stubRefusal(<String, dynamic>{'error': 'no_attempts'});
      await expectLater(
        invokeEdge(client, 'zad-core-intelligence'),
        throwsA(isA<FunctionException>()),
      );
      stubRefusal(<String, dynamic>{'error': kNoTextAttempts}, status: 500);
      await expectLater(
        invokeEdge(client, 'zad-core-intelligence'),
        throwsA(isA<FunctionException>()),
      );
      expect(heard, 0);
    });
  });

  // No fakes between the app and the reply: the real library, and the label
  // the server file really sends. Without it the library hands a String.
  test('a brain reply reaches the app as data, not as text', () async {
    final server = File('../supabase/functions/zad-brain/corsHeaders.ts')
        .readAsStringSync();
    final label = RegExp('"Content-Type": "([^"]+)"').firstMatch(server);
    final real = SupabaseClient(
      'http://localhost',
      'key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient(
        (_) async => http.Response(
          '{"ok":true,"flags":[]}',
          200,
          headers: <String, String>{'content-type': ?label?.group(1)},
        ),
      ),
    );
    addTearDown(real.dispose);
    final reply = await invokeEdge(real, 'zad-brain');
    expect(reply.data, <String, dynamic>{'ok': true, 'flags': <dynamic>[]});
  });

  test(
    'photo calls notify onPhotoCallFinished once on success and refusal',
    () async {
      var status = 200;
      final real = SupabaseClient(
        'http://localhost',
        'key',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
        httpClient: MockClient(
          (_) async => http.Response(
            status == 200 ? '{"ok":true}' : '{"error":"no_attempts"}',
            status,
            headers: const <String, String>{'content-type': 'application/json'},
          ),
        ),
      );
      addTearDown(() async {
        onPhotoCallFinished = null;
        await real.dispose();
      });

      var finished = 0;
      onPhotoCallFinished = () => finished++;

      await invokeEdge(
        real,
        'zad-core-intelligence',
        body: const <String, dynamic>{'action': 'analyze_receipt'},
      );
      expect(finished, 1);

      status = 402;
      await expectLater(
        invokeEdge(
          real,
          'zad-core-intelligence',
          body: const <String, dynamic>{'action': 'analyze_inventory_image'},
        ),
        throwsA(isA<FunctionException>()),
      );
      expect(finished, 2);

      status = 200;
      await invokeEdge(
        real,
        'zad-core-intelligence',
        body: const <String, dynamic>{'action': 'meal_suggestions'},
      );
      expect(finished, 2);
    },
  );
}
