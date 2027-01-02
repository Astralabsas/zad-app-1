// ffChoresOpen picks the Arabic plural form: 1, 2, few (3-10), many (11-99).

import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/generated/zad_l10n_ar.dart';

void main() {
  test('ffChoresOpen uses the Arabic plural forms', () {
    final l = ZadL10nAr();
    expect(l.ffChoresOpen(1), 'مهمة واحدة مفتوحة');
    expect(l.ffChoresOpen(2), 'مهمتين مفتوحتين');
    expect(l.ffChoresOpen(3), '3 مهام مفتوحة');
    expect(l.ffChoresOpen(11), '11 مهمة مفتوحة');
  });
}
