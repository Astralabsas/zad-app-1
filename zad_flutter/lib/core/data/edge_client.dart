/// Every edge-function call goes through [invokeEdge] so one trace id follows
/// a user action from the button, through the function, into the `zad_events`
/// row and Sentry (P1.7).
library;

import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// The header the edge functions read the trace id from.
const String traceHeader = 'x-zad-trace-id';

final Random _random = Random.secure();

/// The server's code when the free day's text AI requests are used up and
/// no ad top-up is left (`zad-core-intelligence/meter.ts`, 402).
const String kNoTextAttempts = 'no_text_attempts';

/// The `zad-core-intelligence` actions that spend a photo attempt
/// (`zad-core-intelligence/meter.ts`, `SCAN_ACTIONS`).
const Set<String> kPhotoEdgeActions = <String>{
  'analyze_receipt',
  'analyze_inventory_image',
  'analyze_medicine_image',
  'identify_medicine_image',
  'analyze_prescription_image',
  'analyze_document_image',
  'analyze_statement',
  'analyze_glucose_meter',
};

/// Hears a 402 refusal of the text AI quota from any call, so one place (the
/// shell's `OutOfAttemptsHost`) can offer the rewarded video, whichever
/// screen asked. The call still throws as before.
void Function()? onTextAttemptsRefused;

/// Called once after every finished photo edge call (success or refusal), so
/// one place (`OutOfAttemptsHost`) refreshes the cached balance.
void Function()? onPhotoCallFinished;

bool _isTextRefusal(FunctionException e) {
  if (e.status != 402) return false;
  final d = e.details;
  return (d is Map && d['error'] == kNoTextAttempts) ||
      (d is String && d.contains(kNoTextAttempts));
}

bool _isPhotoCall(String name, Object? body) =>
    name == 'zad-core-intelligence' &&
    body is Map &&
    kPhotoEdgeActions.contains(body['action']);

/// Whether [error] means the server could not be used at all: no reply, a
/// token it still refuses after the refresh in [invokeEdge], or a 5xx. The
/// server's worded refusals (`serverRefusal`) are told apart first.
bool isServerUnavailable(Object? error) =>
    error is TimeoutException ||
    // 0: the request never got a reply (`FunctionsFetchException`).
    (error is FunctionException &&
        (error.status == 0 || error.status == 401 || error.status >= 500));

/// A new token for a call the server answered 401: after an outage the one in
/// hand can be expired while the session is still good. False: do not retry.
Future<bool> _refreshed(SupabaseClient client) async {
  try {
    if (client.auth.currentSession == null) return false;
    await client.auth.refreshSession();
    return true;
  } on Object catch (e) {
    debugPrint('[edge] refresh after 401 failed: $e');
    return false;
  }
}

/// A fresh 32-hex trace id (the server accepts `[A-Za-z0-9_-]{8,64}`).
String newTraceId() => List<String>.generate(
  16,
  (_) => _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
).join();

/// `client.functions.invoke(name, ...)` plus the trace header, a Sentry tag and
/// breadcrumb. Same arguments, same return, same exception type: on failure the
/// trace id is logged and the original error is rethrown untouched. A 401 is
/// retried once, with the same trace id, after one session refresh.
Future<FunctionResponse> invokeEdge(
  SupabaseClient client,
  String name, {
  Object? body,
  Map<String, String>? headers,
  HttpMethod method = HttpMethod.post,
}) async {
  final traceId = newTraceId();
  final isPhoto = _isPhotoCall(name, body);
  _tell(name, traceId);
  Future<FunctionResponse> send() => client.functions.invoke(
    name,
    body: body,
    headers: <String, String>{...?headers, traceHeader: traceId},
    method: method,
  );
  try {
    try {
      return await send();
    } on FunctionException catch (e) {
      if (e.status != 401 || !await _refreshed(client)) rethrow;
      return await send();
    }
  } on Object catch (e) {
    debugPrint('[edge] $name trace=$traceId failed: $e');
    if (e is FunctionException && _isTextRefusal(e)) {
      onTextAttemptsRefused?.call();
    }
    rethrow;
  } finally {
    if (isPhoto) onPhotoCallFinished?.call();
  }
}

void _tell(String name, String traceId) {
  try {
    unawaited(
      Future<void>.sync(
        () => Sentry.configureScope((s) => s.setTag('trace_id', traceId)),
      ).catchError((Object _) {}),
    );
    unawaited(
      Sentry.addBreadcrumb(
        Breadcrumb(
          message: 'edge $name',
          category: 'edge',
          data: <String, dynamic>{'trace_id': traceId},
        ),
      ),
    );
  } on Object {
    // Telemetry must never break the call (no Sentry in tests or when off).
  }
}
