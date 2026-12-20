import 'package:flutter_test/flutter_test.dart';
import 'package:zad/features/smart_home/domain/ha_address.dart';

void main() {
  test('https is accepted anywhere', () {
    expect(parseHaAddress('https://ha.example.com')?.host, 'ha.example.com');
    expect(parseHaAddress('example.com')?.scheme, 'https');
  });

  test('http is accepted only for a private LAN host', () {
    for (final ok in <String>[
      'http://192.168.1.5:8123',
      '192.168.1.5:8123',
      'http://10.0.0.2:8123',
      'http://172.16.0.9',
      'http://172.31.255.1',
      'http://homeassistant.local:8123',
    ]) {
      expect(parseHaAddress(ok), isNotNull, reason: ok);
    }
    expect(parseHaAddress('http://192.168.1.5:8123')?.port, 8123);
  });

  test('public http and tricky hosts are refused', () {
    for (final bad in <String>[
      'http://example.com',
      'http://8.8.8.8:8123',
      'http://192.168.1.5.evil.com',
      'http://evil.com/192.168.1.5',
      'http://192.168.1.5@evil.com',
      'http://evil.com@192.168.1.5',
      'http://172.32.0.1',
      'http://172.15.0.1',
      'http://11.0.0.1',
      'http://192.169.1.1',
      'http://192.168.1.300',
      'http://local',
      'http://evil.local.com',
      'http://127.0.0.1:8123',
      'http://localhost:8123',
      'http://192.168.1.5/path',
      'http://192.168.1.5?x=1',
      'ftp://192.168.1.5',
      '',
      '   ',
    ]) {
      expect(parseHaAddress(bad), isNull, reason: bad);
    }
  });
}
