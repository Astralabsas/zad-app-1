/// «The balance ran out just now», said by a controller that has no screen of
/// its own (chat, the microphone) to the one place that opens the sheet
/// (`OutOfAttemptsHost`).
///
/// Raised for a fresh refusal only, never for the request sent again after an
/// ad, so the sheet cannot reopen itself in a loop.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/shared/quota/domain/ad_kind.dart';

/// One refusal and how to send the same request again.
@immutable
class OutOfAttempts {
  /// Creates one.
  const new({required this.kind, required this.resend});

  /// What ran out.
  final AdKind kind;

  /// Sends the refused request again, once.
  final Future<void> Function() resend;
}

/// The latest refusal. Every [OutOfAttempts] is a new object, so two in a row
/// are both heard.
class OutOfAttemptsSignal extends Notifier<OutOfAttempts?> {
  @override
  OutOfAttempts? build() => null;

  /// Says [kind] just ran out.
  void raise(AdKind kind, Future<void> Function() resend) =>
      state = OutOfAttempts(kind: kind, resend: resend);
}

/// The signal.
final outOfAttemptsSignalProvider =
    NotifierProvider<OutOfAttemptsSignal, OutOfAttempts?>(
      OutOfAttemptsSignal.new,
    );
