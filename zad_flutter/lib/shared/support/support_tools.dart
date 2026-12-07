/// Whether the support-only tools are drawn: «تشخيص الأتمتة», and the bank
/// parser test with its technical output. Customers never see them. A debug
/// build draws them; any other build needs [kSupportTaps] taps on the version
/// line in settings, and forgets that when the app is closed.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Taps in a row on the version line that open the support tools.
const int kSupportTaps = 7;

/// Opened by hand for this run of the app only; nothing is stored.
final supportUnlockProvider = NotifierProvider<SupportUnlock, bool>(
  SupportUnlock.new,
);

/// Holds whether support opened the tools.
class SupportUnlock extends Notifier<bool> {
  @override
  bool build() => false;

  /// Opens the tools.
  void unlock() => state = true;
}

/// True in a debug build or once unlocked; tests override it.
final supportToolsProvider = Provider<bool>(
  (ref) => kDebugMode || ref.watch(supportUnlockProvider),
);
