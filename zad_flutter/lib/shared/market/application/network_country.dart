/// The country the phone is in now, from the mobile network only.
library;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const MethodChannel _channel = MethodChannel('zad/travel');

/// The mobile network's country alone — null on Wi-Fi without a SIM. Unlike
/// `detectedCountryProvider` it never falls back to the phone's language: a
/// trip must not come from a phone set to English (US) in Cairo.
final networkCountryProvider = FutureProvider<String?>((ref) async {
  try {
    final code = await _channel.invokeMethod<String>('networkCountry');
    return code == null || code.isEmpty ? null : code;
  } on Object {
    return null;
  }
});
