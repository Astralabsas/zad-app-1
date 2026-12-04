// «تسوق من أمازون» on home: a card per shortage side by side, each ordered
// with a tap in the account's own Amazon store; «إضافة» and «اقتراح» when
// nothing is short.

import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/affiliate/domain/affiliate.dart';

void main() {
  test('every need carries the store id of its own store', () {
    expect(amazonSuggestUrl('زيت', 'EG'), endsWith('&tag=zad04-21'));
    expect(amazonSuggestUrl('زيت', 'SA'), endsWith('&tag=zad0b-21'));
  });

  test("«اقتراح» searches the account's own store", () {
    expect(
      amazonSuggestUrl('بيض', 'EG'),
      startsWith('https://www.amazon.eg/s?k='),
    );
    // Every country but Egypt shops amazon.sa until the other stores are
    // set up (owner, 2026-10-10).
    expect(
      amazonSuggestUrl('بيض', 'ae'),
      startsWith('https://www.amazon.sa/s?k='),
    );
    expect(
      amazonSuggestUrl('بيض', 'TR'),
      startsWith('https://www.amazon.sa/s?k='),
    );
    expect(
      amazonSuggestUrl('بيض', 'SA'),
      startsWith('https://www.amazon.sa/s?k='),
    );
    expect(
      amazonSuggestUrl('بيض', null),
      startsWith('https://www.amazon.sa/s?k='),
    );
    expect(
      amazonSuggestUrl('', 'EG'),
      startsWith('https://www.amazon.eg/deals?tag='),
    );
    expect(amazonSuggestUrl('بيض', 'EG'), contains('&tag='));
    // Each store with its own tag: one store's tag earns nothing on another.
    expect(amazonSuggestUrl('بيض', 'EG'), endsWith('&tag=zad04-21'));
    expect(amazonSuggestUrl('بيض', 'SA'), endsWith('&tag=zad0b-21'));
    expect(amazonSuggestUrl('بيض', 'AE'), endsWith('&tag=zad0b-21'));
  });
}
