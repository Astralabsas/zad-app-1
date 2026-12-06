import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/components/zad_network_image.dart';

void main() {
  test('only SHEIN picture hosts get the SHEIN Referer', () {
    for (final url in <String>[
      'https://img.ltwebstatic.com/a.jpg',
      'https://ar.shein.com/a.jpg',
    ]) {
      expect(
        ZadNetworkImage.headersFor(url),
        containsPair('Referer', 'https://ar.shein.com/'),
      );
    }
    for (final url in <String>[
      'https://m.media-amazon.com/a.jpg',
      'https://notshein.com/a.jpg',
      'https://shein.com.evil.example/a.jpg',
      '',
    ]) {
      expect(ZadNetworkImage.headersFor(url), isNull);
    }
  });
}
