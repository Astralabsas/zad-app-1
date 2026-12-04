import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/family/domain/home_style.dart';

HomeStyle _of(String? kind, int? born, {int year = 2026}) =>
    homeStyleFor(memberKind: kind, birthYear: born, thisYear: year);

void main() {
  test('explicit kind decides, whatever the age', () {
    expect(_of('child', null), HomeStyle.simple);
    expect(_of('elder', null), HomeStyle.simple);
    expect(_of('child', 1980), HomeStyle.simple);
  });

  test('age decides when the kind says nothing', () {
    expect(_of(null, 2020), HomeStyle.simple); // 6
    expect(_of(null, 2014), HomeStyle.simple); // 12
    expect(_of(null, 2012), HomeStyle.standard); // 14
    expect(_of('relative', 1950), HomeStyle.simple); // 76
    expect(_of('parent', 1957), HomeStyle.standard); // 69
    expect(_of('parent', 1956), HomeStyle.simple); // 70
    expect(_of('spouse', 1990), HomeStyle.standard);
  });

  test('unknown or impossible stays on the default', () {
    expect(_of(null, null), HomeStyle.standard);
    expect(_of('other', null), HomeStyle.standard);
    expect(_of(null, 2040), HomeStyle.standard);
    expect(_of(null, 1800), HomeStyle.standard);
  });
}
