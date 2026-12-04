// «رحت الموعد؟» (20261202220000): the push names the appointment, the payload
// carries it, and only the button confirms — a tap opens the home.

import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/alerts/data/push_platform.dart';
import 'package:zad/shared/alerts/domain/push_alert.dart';

void main() {
  test('the push names the appointment; another kind does not', () {
    final alert = PushAlert.fromMessage(
      data: const <String, dynamic>{
        'title': 'رحت الموعد؟',
        'body': 'ميعاد «دكتور»: رحت الموعد؟',
        'kind': 'appointment_went_check',
        'appointment_id': 'a-1',
        'voice': '1',
        'speech': 'رحت الموعد؟',
      },
    );
    expect(alert.appointmentId, 'a-1');
    expect(
      PushAlert.fromMessage(
        data: const <String, dynamic>{'appointment_id': 'a-1'},
      ).appointmentId,
      isNull,
    );
  });

  test('a recurring one carries which time was asked about', () {
    final alert = PushAlert.fromMessage(
      data: const <String, dynamic>{
        'kind': 'appointment_went_occurrence',
        'appointment_id': 'a-1',
        'appointment_at': '2026-12-02T10:00:00+00:00',
      },
    );
    expect(alert.appointmentId, 'a-1@2026-12-02T10:00:00+00:00');
    expect(
      appointmentFromCheckPayload(
        appointmentCheckPayload(alert.appointmentId!),
      ),
      alert.appointmentId,
    );
  });

  test("a minor's appointment is marked as theirs, with its time", () {
    final alert = PushAlert.fromMessage(
      data: const <String, dynamic>{
        'kind': 'appointment_went_child',
        'appointment_id': 'a-1',
        'appointment_at': '2026-12-02T10:00:00+00:00',
      },
    );
    expect(alert.appointmentId, 'a-1@2026-12-02T10:00:00+00:00@child');
  });

  test('only the button answers; a tap opens the home', () {
    ({String? went, AlertDestination? opened}) route(String? action) {
      String? went;
      AlertDestination? opened;
      routeNotificationResponse(
        actionId: action,
        payload: appointmentCheckPayload('a-1'),
        onOpened: (d) => opened = d,
        onWent: (id) => went = id,
      );
      return (went: went, opened: opened);
    }

    expect(route(kAppointmentWentActionId), (went: 'a-1', opened: null));
    expect(route(null), (went: null, opened: AlertDestination.home));
  });
}
