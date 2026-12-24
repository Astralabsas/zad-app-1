// A screen the customer cannot reach is a feature that does not exist.
// Pure file scan of lib/: every *_screen.dart must have its class or its
// `showX` open function used from another file, and every ZadScreens field
// must be called from somewhere other than its own binding.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// shortcut: unreachable today, wired in plan step 5 (توصيل المدفون).
/// The test also fails when one of these becomes reachable, so delete it here.
const _orphanScreens = <String>{};

/// shortcut: unreachable today, wired in plan step 5 (توصيل المدفون).
const _orphanFields = <String>{};

String _code(File f) => f
    .readAsStringSync()
    .split('\n')
    .where((l) => !l.trimLeft().startsWith('//'))
    .join('\n');

bool _uses(String code, String name) => RegExp('\\b$name\\b').hasMatch(code);

void main() {
  final lib = Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .toList();
  final codes = {for (final f in lib) f.path: _code(f)};
  bool isReg(String p) =>
      p.endsWith('zad_screens.dart') || p.endsWith('screens_wiring.dart');
  final wiring = codes.entries
      .firstWhere((e) => e.key.endsWith('screens_wiring.dart'))
      .value;

  // `ZadScreens.field = <expr>;` -> identifiers on the right-hand side.
  final bound = <String, Set<String>>{};
  for (final m in RegExp(r'ZadScreens\.(\w+)\s*=([^;]*);').allMatches(wiring)) {
    bound[m[1]!] = RegExp(r'\w+').allMatches(m[2]!).map((x) => x[0]!).toSet();
  }
  final contract = codes.entries
      .firstWhere((e) => e.key.endsWith('zad_screens.dart'))
      .value;
  bool calledOutside(String name) => codes.entries.any(
    (e) => !isReg(e.key) && _uses(e.value, 'ZadScreens\\.$name'),
  );
  // Called by a page, or by a step of the contract itself that a page calls.
  bool fieldCalled(String field) =>
      calledOutside(field) ||
      RegExp(
            r'static Future<\w+> (\w+)\(BuildContext context\) async \{(.*?)\n  \}',
            dotAll: true,
          )
          .allMatches(contract)
          .any((m) => _uses(m[2]!, field) && calledOutside(m[1]!));

  test('every screen under lib/features is reachable', () {
    final orphans = <String>{};
    final screens = lib.where(
      (f) =>
          RegExp(r'lib/features/[^/]+/presentation/[^/]*_screen\.dart$')
              .hasMatch(f.path),
    );
    for (final f in screens) {
      final src = codes[f.path]!;
      final names = {
        for (final m in RegExp(
          r'^class (\w+(?:Screen|Section|World))\b',
          multiLine: true,
        ).allMatches(src))
          m[1]!,
        for (final m in RegExp(
          r'^[\w<>?]+ (show\w+)\(',
          multiLine: true,
        ).allMatches(src))
          m[1]!,
      };
      final reachable = names.any((n) {
        if (codes.entries.any(
          (e) => e.key != f.path && !isReg(e.key) && _uses(e.value, n),
        )) {
          return true;
        }
        return bound.entries.any(
          (b) => b.value.contains(n) && fieldCalled(b.key),
        );
      });
      if (!reachable) orphans.add(f.path.split('/').last);
    }
    expect(
      orphans,
      _orphanScreens,
      reason:
          'New orphan screen, or an allowlisted one became reachable '
          '(remove it from _orphanScreens).',
    );
  });

  test('every ZadScreens field is called outside its binding', () {
    final fields = RegExp(
      r'static late [^;]*?\b(\w+);',
      dotAll: true,
    ).allMatches(contract).map((m) => m[1]!).toSet();
    expect(fields, isNotEmpty);
    expect(
      fields.where((f) => !fieldCalled(f)).toSet(),
      _orphanFields,
      reason: 'ZadScreens field nobody calls (or allowlisted one now called).',
    );
  });
}
