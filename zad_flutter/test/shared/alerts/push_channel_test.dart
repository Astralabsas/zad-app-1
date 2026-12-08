import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/alerts/domain/push_alert.dart';

void main() {
  test('the server names the channel; without one the alert has none', () {
    PushAlert read(Map<String, dynamic> data) =>
        PushAlert.fromMessage(data: data);
    expect(read({'channel': 'zad_sos'}).channelId, kSosChannelId);
    expect(
      read({'channel': 'zad_family_chat'}).channelId,
      kFamilyChatChannelId,
    );
    expect(read({'title': 't'}).channelId, isNull);
  });
}
