/// `analyze_glucose_meter` on zad-core-intelligence: numbers off the meter's
/// screen, for the patient to confirm. Saves and alerts nothing.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/edge_client.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/shared/glucose/domain/glucose.dart';

/// What the photo gave; the unit and time are null when not on the screen.
typedef MeterRead = ({double value, GlucoseUnit? unit, String? time});

/// Reads one photo; null when nothing certain was read.
typedef MeterScan = Future<MeterRead?> Function(Uint8List image);

/// The server's answer.
MeterRead? meterReadFrom(Object? data) {
  final reading = data is Map ? data['reading'] : null;
  if (reading is! Map) return null;
  final value = reading['value'];
  if (value is! num || value <= 0) return null;
  return (
    value: value.toDouble(),
    unit: GlucoseUnit.of(reading['unit']),
    time: reading['time'] as String?,
  );
}

/// The real call.
final meterScanProvider = Provider<MeterScan>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return (image) async {
    final response = await invokeEdge(
      client,
      'zad-core-intelligence',
      body: <String, dynamic>{
        'action': 'analyze_glucose_meter',
        'user_id': client.auth.currentUser?.id,
        'payload': <String, dynamic>{
          'image_base64': base64Encode(image),
          'mime_type': 'image/jpeg',
        },
      },
    );
    return meterReadFrom(response.data);
  };
});
