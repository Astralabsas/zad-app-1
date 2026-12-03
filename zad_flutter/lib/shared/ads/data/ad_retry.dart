/// When a failed ad load is tried again: after 30 s, 60 s and 120 s, then no
/// more for that placement.
library;

import 'dart:async';

/// One placement's retries.
class AdRetry {
  /// The waits, in order.
  static const List<Duration> delays = <Duration>[
    Duration(seconds: 30),
    Duration(seconds: 60),
    Duration(seconds: 120),
  ];

  Timer? _timer;
  int _used = 0;

  /// Runs [load] after the next wait; nothing once the waits are used up or
  /// while one is already running.
  void schedule(void Function() load) {
    if (_used >= delays.length || (_timer?.isActive ?? false)) return;
    _timer = Timer(delays[_used++], load);
  }

  /// Drops the pending retry.
  void cancel() => _timer?.cancel();
}
