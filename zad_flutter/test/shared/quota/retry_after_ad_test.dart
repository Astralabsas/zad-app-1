// Running the refused request again once an ad has paid for it.

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/shared/quota/application/retry_after_ad.dart';

FunctionException _refusal(int status) => FunctionException(
  status: status,
  details: <String, Object?>{'error': 'no_attempts', 'message': 'خلصت'},
);

void main() {
  final waits = <Duration>[];
  Future<void> wait(Duration d) async => waits.add(d);
  setUp(waits.clear);

  test('waits, runs once, and returns when it went through', () async {
    var runs = 0;
    final r = await retryAfterAd<int>(run: () async => ++runs, wait: wait);
    expect(r, 1);
    expect(waits, <Duration>[adRetryDelays.first]);
  });

  test('a refused result is tried again after the next delay', () async {
    var runs = 0;
    final r = await retryAfterAd<int>(
      run: () async => ++runs,
      refusedResult: (n) => n < 2,
      wait: wait,
    );
    expect(r, 2);
    expect(waits, adRetryDelays);
  });

  test('a 402 is tried again, and the last answer is the final one', () async {
    var runs = 0;
    await expectLater(
      retryAfterAd<int>(
        run: () async {
          runs++;
          throw _refusal(402);
        },
        wait: wait,
      ),
      throwsA(isA<FunctionException>()),
    );
    expect(runs, adRetryDelays.length);
  });

  test('a 402 then success returns the success', () async {
    var runs = 0;
    final r = await retryAfterAd<String>(
      run: () async {
        if (++runs == 1) throw _refusal(402);
        return 'ok';
      },
      wait: wait,
    );
    expect(r, 'ok');
  });

  test('any other error is rethrown at once', () async {
    var runs = 0;
    await expectLater(
      retryAfterAd<int>(
        run: () async {
          runs++;
          throw _refusal(500);
        },
        wait: wait,
      ),
      throwsA(isA<FunctionException>()),
    );
    expect(runs, 1);
  });

  test('the last refused result is returned, not thrown', () async {
    final r = await retryAfterAd<int>(
      run: () async => 7,
      refusedResult: (_) => true,
      wait: wait,
    );
    expect(r, 7);
    expect(waits, adRetryDelays);
  });
}
