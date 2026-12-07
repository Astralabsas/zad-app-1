import 'package:flutter_test/flutter_test.dart';
import 'package:zad/features/nearby/domain/popular_stores.dart';

Map<String, Object?> row(
  String country,
  String key,
  int rank, {
  String? url,
  bool active = true,
}) => <String, Object?>{
  'country': country,
  'store_key': key,
  'name': key,
  'url': url ?? 'https://www.$key.example.com/',
  'rank': rank,
  'is_active': active,
};

void main() {
  test('keeps only the account country, in rank order, one per key', () {
    final out = popularStoresFor(<Object?>[
      row('TR', 'migros', 5),
      row('TR', 'trendyol', 2),
      row('AE', 'noon', 1),
      row('TR', 'trendyol', 9),
    ], 'tr');
    expect(out.map((s) => s.key), <String>['trendyol', 'migros']);
  });

  test('drops inactive, non-https and SHEIN home pages', () {
    final out = popularStoresFor(<Object?>[
      row('EG', 'a', 1, active: false),
      row('EG', 'b', 2, url: 'http://b.example.com/'),
      row('EG', 'shein', 3, url: 'https://www.shein.com/'),
      row('EG', 'noon', 4),
      'junk',
      null,
    ], 'EG');
    expect(out.map((s) => s.key), <String>['noon']);
  });

  test('no country, a bad country or no rows is an empty list', () {
    expect(popularStoresFor(<Object?>[row('EG', 'noon', 1)], null), isEmpty);
    expect(popularStoresFor(<Object?>[row('EG', 'noon', 1)], 'EGY'), isEmpty);
    expect(popularStoresFor(<Object?>[row('EG', 'noon', 1)], 'SA'), isEmpty);
    expect(popularStoresFor(null, 'EG'), isEmpty);
  });
}
