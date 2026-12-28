import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:zad/core/update/client_info.dart';

PackageInfo _info(String? installer) => PackageInfo(
  appName: 'Zad',
  packageName: 'com.aistudio.zad.wrtqvx',
  version: '1.4.2',
  buildNumber: '2300',
  installerStore: installer,
);

void main() {
  test('a copy from Google Play', () {
    expect(
      clientInfo(_info('com.android.vending'), system: '14'),
      'zad/1.4.2+2300; store=play; platform=Android; platform-version=14',
    );
  });

  test('a copy from a file', () {
    expect(
      clientInfo(_info(null), system: '14'),
      'zad/1.4.2+2300; store=file; platform=Android; platform-version=14',
    );
  });

  test('only header-safe characters, whatever the phone says', () {
    final value = clientInfo(_info(null), system: 'أندرويد\n14');
    expect(value.codeUnits, everyElement(inInclusiveRange(0x20, 0x7E)));
  });
}
