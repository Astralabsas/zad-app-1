import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_look.dart';
import 'package:zad/core/design/zad_look_setting.dart';

void main() {
  test('luxe by default; picking a look changes the tokens', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    expect(c.read(zadLookProvider), kDefaultZadLook);
    final before = zadLookTokens(c.read(zadLookProvider)).bg;
    c.read(zadLookProvider.notifier).set(ZadLook.living);
    expect(c.read(zadLookProvider), ZadLook.living);
    expect(zadLookTokens(c.read(zadLookProvider)).bg, isNot(before));
  });
}
