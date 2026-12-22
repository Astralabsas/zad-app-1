import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_look.dart';

void main() {
  test('default is the living home', () {
    expect(kDefaultZadLook, ZadLook.living);
  });

  test('zadLookFromName handles known, unknown and null', () {
    expect(zadLookFromName('calm'), ZadLook.calm);
    expect(zadLookFromName('living'), ZadLook.living);
    expect(zadLookFromName(null), kDefaultZadLook);
    expect(zadLookFromName('x'), kDefaultZadLook);
  });

  test('every ZadLook.name round-trips', () {
    for (final look in ZadLook.values) {
      expect(zadLookFromName(look.name), look);
    }
  });

  test('isDark reflects background luminance', () {
    expect(zadLookTokens(ZadLook.luxe).isDark, isTrue);
    expect(zadLookTokens(ZadLook.calm).isDark, isFalse);
    expect(zadLookTokens(ZadLook.living).isDark, isFalse);
  });

  test('exact values match design spec', () {
    expect(zadLookTokens(ZadLook.luxe).accent, const Color(0xFFE7D3A1));
    expect(zadLookTokens(ZadLook.living).budgetGradient.length, 2);
    expect(
      zadLookTokens(ZadLook.living).budgetGradient.first,
      const Color(0xFFE0682F),
    );
    expect(zadLookTokens(ZadLook.calm).bg, const Color(0xFFF4F6F3));
  });

  test('every look satisfies basic constraints', () {
    for (final look in ZadLook.values) {
      final tokens = zadLookTokens(look);
      expect(tokens.budgetGradient.length, greaterThanOrEqualTo(2));
      expect(tokens.ink, isNot(tokens.bg));
    }
  });
}
