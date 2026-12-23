import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/appointments/presentation/appointments_screen.dart';

void main() {
  test('each failure says what to do about it', () {
    expect(
      appointmentSaveError(
        const PostgrestException(message: 'x', code: '23514'),
        zadL10nArabic,
      ),
      contains('من ٢ لـ١٦٠ حرف'),
    );
    expect(
      appointmentSaveError(
        const PostgrestException(message: 'x', code: '42501'),
        zadL10nArabic,
      ),
      contains('الجلسة انتهت'),
    );
    expect(
      appointmentSaveError(const SocketException('offline'), zadL10nArabic),
      contains('مفيش نت'),
    );
    expect(
      appointmentSaveError(TimeoutException('slow'), zadL10nArabic),
      contains('مفيش نت'),
    );
    expect(
      appointmentSaveError(StateError('?'), zadL10nArabic),
      'ماتسجلش الميعاد، جرّب تاني.',
    );
  });

  test('a refusal the outbox recorded still names its cause', () {
    const recorded =
        'PostgrestException(message: new row violates check constraint, '
        'code: 23514, details: null, hint: null)';
    expect(
      appointmentSaveError(appointmentRefusal(recorded), zadL10nArabic),
      contains('من ٢ لـ١٦٠ حرف'),
    );
    expect(
      appointmentSaveError(appointmentRefusal(null), zadL10nArabic),
      'ماتسجلش الميعاد، جرّب تاني.',
    );
  });

  test('an unknown code or server message never reaches the screen', () {
    for (final error in const <PostgrestException>[
      PostgrestException(message: 'relation missing', code: '42P01'),
      PostgrestException(message: 'relation missing'),
    ]) {
      expect(
        appointmentSaveError(error, zadL10nArabic),
        'ماتسجلش الميعاد، جرّب تاني.',
      );
    }
  });
}
