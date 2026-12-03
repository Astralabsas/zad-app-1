/// Running the refused request again once an ad has paid for it.
///
/// A customer out of attempts watches an ad, and the reward reaches the
/// balance through the server (SSV) a few seconds later. Making them retype,
/// re-record or re-shoot what they just asked for is the dead end this
/// removes: the screen keeps the audio, the image or the message in memory and
/// hands [retryAfterAd] a closure that sends it again.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:zad/shared/quota/domain/server_refusal.dart';

/// How long after the ad the request is tried: SSV usually lands within a few
/// seconds, sometimes later. The last try is the final one.
const List<Duration> adRetryDelays = <Duration>[
  Duration(seconds: 3),
  Duration(seconds: 7),
];

/// Waits, then runs [run]; if the server still says the attempts are out, it
/// waits for the next delay and runs it again.
///
/// A refusal does not spend an attempt, so a second try costs nothing. The
/// result is the last answer, refused or not: [refusedResult] says whether a
/// returned value is still «out of attempts» (chat answers with a 200 and a
/// flag), and a thrown 402 is read through [serverRefusal]. Any other error is
/// rethrown at once. [wait] is a seam for tests.
Future<T> retryAfterAd<T>({
  required Future<T> Function() run,
  bool Function(T result)? refusedResult,
  List<Duration> delays = adRetryDelays,
  Future<void> Function(Duration) wait = _wait,
}) async {
  assert(delays.isNotEmpty, 'at least one try');
  for (var i = 0; i < delays.length; i++) {
    final last = i == delays.length - 1;
    await wait(delays[i]);
    try {
      final result = await run();
      if (last || !(refusedResult?.call(result) ?? false)) return result;
    } on Object catch (error) {
      if (last || !(serverRefusal(error)?.outOfAttempts ?? false)) rethrow;
    }
  }
  throw StateError('unreachable');
}

/// [retryAfterAd] for a controller that keeps its refusal in its state
/// instead of throwing it: [run] sends again, [error] reads what it was left
/// with. The state already says how it ended, so nothing is thrown.
Future<void> retryStateAfterAd({
  required Future<void> Function() run,
  required Object? Function() error,
  List<Duration> delays = adRetryDelays,
}) async {
  try {
    await retryAfterAd<void>(
      delays: delays,
      run: () async {
        await run();
        final left = error();
        if (left != null) Error.throwWithStackTrace(left, StackTrace.current);
      },
    );
  } on Object catch (e) {
    debugPrint('[ads] still refused after the ad: $e');
  }
}

Future<void> _wait(Duration d) => Future<void>.delayed(d);
