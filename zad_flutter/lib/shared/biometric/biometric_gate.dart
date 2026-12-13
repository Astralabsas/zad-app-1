/// Fingerprint or face (or the phone's own lock) before something private
/// opens. The plugin lives here only; screens and tests use [BiometricGate].
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';

/// How a prompt ended.
enum BiometricOutcome {
  /// The person proved it is them.
  passed,

  /// The person backed out; stay out.
  cancelled,

  /// No sensor, nothing enrolled, or the plugin failed: never lock anyone out.
  unavailable,
}

/// The phone's biometric prompt.
abstract interface class BiometricGate {
  /// True when the phone can check fingerprint or face and one is enrolled.
  Future<bool> isAvailable();

  /// Asks once, showing [reason]. The phone's own lock may stand in for a
  /// broken sensor.
  Future<BiometricOutcome> authenticate(String reason);
}

/// The real one, over local_auth.
class LocalAuthGate implements BiometricGate {
  /// Creates it.
  const new();

  static final LocalAuthentication _auth = LocalAuthentication();

  @override
  Future<bool> isAvailable() async {
    try {
      final supported =
          await _auth.canCheckBiometrics || await _auth.isDeviceSupported();
      return supported && (await _auth.getAvailableBiometrics()).isNotEmpty;
    } on Object catch (e) {
      debugPrint('biometric check failed: $e');
      return false;
    }
  }

  @override
  Future<BiometricOutcome> authenticate(String reason) async {
    try {
      final ok = await _auth.authenticate(localizedReason: reason);
      return ok ? BiometricOutcome.passed : BiometricOutcome.cancelled;
    } on LocalAuthException catch (e) {
      return switch (e.code) {
        LocalAuthExceptionCode.userCanceled ||
        LocalAuthExceptionCode.systemCanceled ||
        LocalAuthExceptionCode.timeout ||
        LocalAuthExceptionCode.authInProgress => BiometricOutcome.cancelled,
        _ => BiometricOutcome.unavailable,
      };
    } on Object catch (e) {
      debugPrint('biometric prompt failed: $e');
      return BiometricOutcome.unavailable;
    }
  }
}

/// The gate; tests replace it.
final Provider<BiometricGate> biometricGateProvider = Provider<BiometricGate>(
  (ref) => const LocalAuthGate(),
);
