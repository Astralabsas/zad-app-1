// English «items» counts read as a plural: "1 item", not "1 items".

import 'dart:ui' show Locale;

import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/l10n/generated/zad_l10n.dart';

void main() {
  final en = lookupZadL10n(const Locale('en'));

  test('English items count uses singular for 1 and plural otherwise', () {
    expect(en.homeWidgetPantryCount(1), '1 item');
    expect(en.homeWidgetPantryCount(2), '2 items');
    expect(en.houseMapItems(1), '1 item');
    expect(en.houseMapItems(2), '2 items');
  });
}
