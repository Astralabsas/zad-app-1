// The product rules, on the cases the server also runs
// (supabase/functions/_shared/productKind_test.ts).

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/inventory/domain/product_identity.dart';
import 'package:zad/shared/inventory/domain/receipt_intake.dart';

void main() {
  final cases =
      jsonDecode(
            File('test/fixtures/product_identity_cases.json').readAsStringSync(),
          )
          as Map<String, dynamic>;
  List<List<dynamic>> list(String key) =>
      (cases[key] as List<dynamic>).cast<List<dynamic>>();

  test('the shared identity cases', () {
    for (final c in list('identify')) {
      expect(
        identifyProduct(c[0] as String).label,
        c[1],
        reason: c[0] as String,
      );
    }
  });

  test('two variants of one type are two things', () {
    for (final c in list('differentVariants')) {
      final a = c[0] as String;
      final b = c[1] as String;
      expect(differentVariants(a, b), c[2], reason: '$a | $b');
      if (c[2] as bool) expect(itemNamesMatch(a, b), isFalse, reason: a);
    }
  });
}
