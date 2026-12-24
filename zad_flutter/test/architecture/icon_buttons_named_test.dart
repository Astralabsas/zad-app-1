// Every IconButton says what it does. Its tooltip is what a screen reader
// reads, what a long press shows, and what a test script can find. An
// IconButton without `tooltip:` is an unnamed button, so this fails with the
// file:line of each one.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// One backslash, written without an escape in the source.
const int _backslash = 0x5c;

/// Files allowed to keep an unnamed IconButton. Empty on purpose: add a file
/// here only with a reason written next to it.
const Set<String> _allowList = <String>{};

/// `IconButton(`, `IconButton.filled(`, `IconButton.filledTonal(`,
/// `IconButton.outlined(`. `IconButton.styleFrom(` is not a button, so it is
/// left out.
final RegExp _ctor = RegExp(
  r'(?<![\w.])IconButton(?:\.(?:filledTonal|filled|outlined))?\(',
);

/// Index of the `)` that closes the `(` at [open], skipping strings and
/// comments. Returns -1 when it never closes.
int _closeOf(String s, int open) {
  var depth = 0;
  var i = open;
  while (i < s.length) {
    final c = s[i];
    if (c == '/' && i + 1 < s.length && s[i + 1] == '/') {
      final nl = s.indexOf('\n', i);
      if (nl < 0) return -1;
      i = nl + 1;
      continue;
    }
    if (c == '/' && i + 1 < s.length && s[i + 1] == '*') {
      final end = s.indexOf('*/', i + 2);
      if (end < 0) return -1;
      i = end + 2;
      continue;
    }
    if (c == "'" || c == '"') {
      i = _endOfString(s, i);
      continue;
    }
    if (c == '(' || c == '[' || c == '{') depth++;
    if (c == ')' || c == ']' || c == '}') {
      depth--;
      if (depth == 0) return i;
    }
    i++;
  }
  return -1;
}

/// Index just after the string literal that starts at [start].
int _endOfString(String s, int start) {
  final q = s[start];
  final triple = s.startsWith(q * 3, start);
  if (triple) {
    final end = s.indexOf(q * 3, start + 3);
    return end < 0 ? s.length : end + 3;
  }
  var i = start + 1;
  while (i < s.length) {
    if (s.codeUnitAt(i) == _backslash) {
      i += 2;
      continue;
    }
    if (s[i] == q || s[i] == '\n') return i + 1;
    i++;
  }
  return s.length;
}

/// True when a top-level argument of the call from [open] to [close] is
/// `tooltip:`. Nested calls (an Icon inside, a Tooltip inside a child) do
/// not count.
bool _hasTopLevelTooltip(String s, int open, int close) {
  var depth = 0;
  var argStart = open + 1;
  var i = open + 1;
  bool named(int from, int to) {
    final arg = s.substring(from, to).replaceAll(RegExp(r'//[^\n]*'), '');
    return RegExp(r'^\s*tooltip\s*:').hasMatch(arg);
  }

  while (i < close) {
    final c = s[i];
    if (c == "'" || c == '"') {
      i = _endOfString(s, i);
      continue;
    }
    if (c == '(' || c == '[' || c == '{') depth++;
    if (c == ')' || c == ']' || c == '}') depth--;
    if (c == ',' && depth == 0) {
      if (named(argStart, i)) return true;
      argStart = i + 1;
    }
    i++;
  }
  return named(argStart, close);
}

/// Lines of [s] where a `(` opens an IconButton call with no top-level
/// `tooltip:`.
List<int> _unnamedLines(String s) {
  final lines = <int>[];
  for (final m in _ctor.allMatches(s)) {
    final open = m.end - 1;
    final close = _closeOf(s, open);
    if (close < 0) continue;
    if (_hasTopLevelTooltip(s, open, close)) continue;
    lines.add('\n'.allMatches(s.substring(0, m.start)).length + 1);
  }
  return lines;
}

void main() {
  test('every IconButton under lib/ has a tooltip', () {
    final root = Directory('lib');
    final files =
        root
            .listSync(recursive: true)
            .whereType<File>()
            .where((f) => f.path.endsWith('.dart'))
            .where((f) => !f.path.endsWith('.g.dart'))
            .where((f) => !f.path.contains('/generated/'))
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path));

    final missing = <String>[];
    for (final f in files) {
      final path = f.path.replaceAll(String.fromCharCode(_backslash), '/');
      if (_allowList.contains(path)) continue;
      final text = f.readAsStringSync();
      for (final line in _unnamedLines(text)) {
        missing.add('$path:$line');
      }
    }

    expect(
      missing,
      isEmpty,
      reason:
          'IconButton without tooltip: (add tooltip: context.l10n.<key>)\n'
          '${missing.join('\n')}',
    );
  });
}
