// A message with a button leaves by itself.
//
// Flutter keeps a SnackBar that has an action on screen until it is pressed or
// swept away. «اتسجّل المصروف · تراجع» stayed over the camera, voice and text
// buttons of every page, so they took no press (emulator, 2026-12-23).

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every SnackBar with an action passes persist: false', () {
    final offenders = <String>[];
    final call = RegExp(r'\bSnackBar\(');
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final source = entity.readAsStringSync();
      for (final match in call.allMatches(source)) {
        final args = _arguments(source, match.end);
        if (RegExp(r'\baction:').hasMatch(args) &&
            !args.contains('persist: false')) {
          final line =
              '\n'.allMatches(source.substring(0, match.start)).length + 1;
          offenders.add('${entity.path}:$line');
        }
      }
    }
    expect(offenders, isEmpty, reason: 'add `persist: false`');
  });
}

/// The argument list that opens just before [start], up to its closing paren.
String _arguments(String source, int start) {
  var depth = 1;
  for (var i = start; i < source.length; i++) {
    final c = source[i];
    if (c == '(') depth++;
    if (c == ')' && --depth == 0) return source.substring(start, i);
  }
  return source.substring(start);
}
