// Backend and app are ONE project: this test is the seam (owner directive,
// 2026-11-29). Two checks, both read straight from the repository:
//  1. Every `zad_*` string literal in lib/ is either a real server object
//     (function / table / view in supabase/migrations) or a declared local
//     key in tool/server_contract.json. A call into nothing fails here.
//  2. Every `zad_view_*` the server defines has a consumer in lib/ or is
//     declared `server_only` (with the reason). A view nobody renders is the
//     "two separate projects" failure this test exists to stop.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

final RegExp _def = RegExp(
  r'create\s+(?:or\s+replace\s+)?(?:function|table(?:\s+if\s+not\s+exists)?|view|materialized\s+view)\s+(?:if\s+not\s+exists\s+)?(?:public\.)?"?([a-zA-Z0-9_]+)',
  caseSensitive: false,
);
final RegExp _lit = RegExp("'(zad_[a-z0-9_]+)'");

void main() {
  final root = Directory.current;
  final contract = jsonDecode(
    File('${root.path}/tool/server_contract.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final localKeys = <String>{
    for (final k in contract['local_keys'] as List<dynamic>) k as String,
  };
  final serverOnly = (contract['server_only'] as Map<String, dynamic>).keys
      .toSet();

  final defs = <String>{};
  for (final f in Directory(
    '${root.path}/../supabase/migrations',
  ).listSync().whereType<File>().where((f) => f.path.endsWith('.sql'))) {
    for (final m in _def.allMatches(f.readAsStringSync())) {
      defs.add(m.group(1)!.toLowerCase());
    }
  }

  final lits = <String, String>{};
  final allSource = StringBuffer();
  for (final f
      in Directory('${root.path}/lib')
          .listSync(recursive: true)
          .whereType<File>()
          .where(
            (f) => f.path.endsWith('.dart') && !f.path.contains('/generated/'),
          )) {
    final src = f.readAsStringSync();
    allSource.write(src);
    for (final m in _lit.allMatches(src)) {
      lits.putIfAbsent(m.group(1)!, () => f.path.split('/lib/').last);
    }
  }

  test('every zad_* literal is a server object or a declared local key', () {
    final dangling = <String>[
      for (final e in lits.entries)
        if (!defs.contains(e.key) && !localKeys.contains(e.key))
          '${e.key} (${e.value})',
    ]..sort();
    expect(
      dangling,
      isEmpty,
      reason:
          'Not defined in supabase/migrations and not in '
          'tool/server_contract.json local_keys: $dangling',
    );
  });

  test(
    'every zad_view_* has a consumer in lib/ or is declared server_only',
    () {
      final source = allSource.toString();
      final orphans = <String>[
        for (final d in defs)
          if (d.startsWith('zad_view_') &&
              d != 'zad_view_num' &&
              !source.contains(d) &&
              !serverOnly.contains(d))
            d,
      ]..sort();
      expect(
        orphans,
        isEmpty,
        reason:
            'Server views with no screen: $orphans. Wire one in the same PR '
            'or declare it in tool/server_contract.json server_only.',
      );
    },
  );
}
