/// The bank channel's state sent to the server while the app is closed
/// (ZAD_BANK_WATCH). The listener's watchdog wakes the headless engine every
/// few hours; if the channel stopped after it had worked, this tells the
/// server, which tells the customer (Telegram, with a link to the enable
/// screen). Only the problem states leave the phone, and only when the state
/// changed or a day passed: a healthy phone sends nothing.
library;

import 'package:zad/shared/bank/application/bank_access_controller.dart';
import 'package:zad/shared/bank/data/device_send_key.dart';

/// Where the last background pulse is kept (the device's secure store, the one
/// place the headless engine and the app both read).
const String kBankPulseLastKey = 'bank_pulse_last';

/// At most one pulse of the same state per day.
const Duration kBackgroundPulseEvery = Duration(hours: 24);

/// `off` or `stalled` when the channel stopped after working, else null.
String? backgroundPulseState(BankAccessState s) {
  if (!s.stoppedAfterWorking) return null;
  return bankPulseEvent(s.health).substring('bank.'.length);
}

/// Whether [state] is worth sending given the last one sent.
bool backgroundPulseDue({
  required String state,
  required String? lastState,
  required DateTime? lastAt,
  required DateTime now,
}) =>
    lastState != state ||
    lastAt == null ||
    now.difference(lastAt) >= kBackgroundPulseEvery;

/// Reads the device's state, and sends it when due. [send] posts the
/// `bank_pulse` body with the device key. A phone that is fine clears the
/// memory so the next stop is sent at once.
Future<bool> runBackgroundPulse({
  required BankAccessState reading,
  required DeviceKeyVault vault,
  required Future<void> Function(Map<String, dynamic> body) send,
  required DateTime now,
}) async {
  final state = backgroundPulseState(reading);
  if (state == null) {
    await vault.delete(kBankPulseLastKey);
    return false;
  }
  final raw = await vault.read(kBankPulseLastKey);
  final parts = raw?.split('|');
  final lastAt = parts != null && parts.length == 2
      ? DateTime.tryParse(parts[1])
      : null;
  if (!backgroundPulseDue(
    state: state,
    lastState: parts?.first,
    lastAt: lastAt,
    now: now,
  )) {
    return false;
  }
  await send(<String, dynamic>{'action': 'bank_pulse', 'state': state});
  await vault.write(kBankPulseLastKey, '$state|${now.toIso8601String()}');
  return true;
}
