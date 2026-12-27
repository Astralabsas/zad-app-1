// Every icon-only button says what it does. Its tooltip or semantics label is
// what a screen reader reads, what a long press shows, and what a test script
// can find. Any unnamed icon-only button under lib/ fails this guard with its
// file:line.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// One backslash, written without an escape in the source.
const int _backslash = 0x5c;

/// Files allowed to keep an unnamed icon-only button. Empty on purpose: add a
/// file here only with a reason written next to it.
const Set<String> _allowList = <String>{};

/// Tooltip-bearing icon-only Material buttons:
/// - `IconButton(`, `.filled(`, `.filledTonal(`, `.outlined(`
///   (not `.styleFrom`)
/// - `FloatingActionButton(`, `.small(`, `.large(` (not `.extended`)
/// - `PopupMenuButton(` / `PopupMenuButton<T>(`
final RegExp _tooltipButtonCtor = RegExp(
  r'(?<![\w.])(?:'
  r'IconButton(?:\.(?:filledTonal|filled|outlined))?'
  r'|FloatingActionButton(?:\.(?:small|large))?'
  r'|PopupMenuButton(?:\s*<[^()]*>)?'
  r')\(',
);

/// Single-child tappable wrappers that can be turned into icon-only buttons
/// without using `IconButton`.
final RegExp _tappableButtonCtor = RegExp(
  r'(?<![\w.])(?:'
  'InkWell|InkResponse|ZadPressable'
  r'|ElevatedButton|FilledButton(?:\.tonal)?|OutlinedButton|TextButton'
  r')\(',
);

final RegExp _iconCall = RegExp(r'(?<![\w.])Icon\(');
final RegExp _visibleTextCall = RegExp(
  r'(?<![\w.])(?:Text|RichText|AutoSizeText|ZadBadge)\(',
);
final RegExp _childrenArg = RegExp(r'\bchildren\s*:');
final RegExp _excludeSemanticsCall = RegExp(r'(?<![\w.])ExcludeSemantics\(');
final RegExp _semanticsCall = RegExp(r'(?<![\w.])Semantics\(');
final RegExp _tooltipCall = RegExp(r'(?<![\w.])Tooltip\(');
final RegExp _semanticLabelArg = RegExp(r'\bsemanticLabel\s*:\s*([^,)\n]+)');
final RegExp _blankString = RegExp(
  r'''^r?(?:"""\s*"""|\'\'\'\s*\'\'\'|"\s*"|\'\s*\')$''',
);

/// Masks comments into spaces and string interiors into `'x'` (preserving
/// quotes, whitespace, and newlines) so line numbers stay exact while comments
/// and string contents never confuse paren matching or constructor detection.
String _maskCommentsAndStrings(String s) {
  final out = StringBuffer();
  var i = 0;
  while (i < s.length) {
    final c = s[i];
    if (c == '/' && i + 1 < s.length && s[i + 1] == '/') {
      while (i < s.length && s[i] != '\n') {
        out.write(' ');
        i++;
      }
      continue;
    }
    if (c == '/' && i + 1 < s.length && s[i + 1] == '*') {
      out.write('  ');
      i += 2;
      while (i < s.length) {
        if (s[i] == '*' && i + 1 < s.length && s[i + 1] == '/') {
          out.write('  ');
          i += 2;
          break;
        }
        out.write(s[i] == '\n' ? '\n' : ' ');
        i++;
      }
      continue;
    }
    final isRaw =
        c == 'r' &&
        i + 1 < s.length &&
        (s[i + 1] == "'" || s[i + 1] == '"') &&
        (i == 0 || !RegExp(r'[\w$]').hasMatch(s[i - 1]));
    if (isRaw || c == "'" || c == '"') {
      if (isRaw) {
        out.write('r');
        i++;
      }
      final q = s[i];
      final triple = s.startsWith(q * 3, i);
      final delim = triple ? q * 3 : q;
      out.write(delim);
      i += delim.length;
      while (i < s.length) {
        if (!isRaw && s.codeUnitAt(i) == _backslash && i + 1 < s.length) {
          out.write(s[i + 1] == '\n' ? ' \n' : 'xx');
          i += 2;
          continue;
        }
        if (triple) {
          if (s.startsWith(delim, i)) {
            out.write(delim);
            i += 3;
            break;
          }
        } else if (s[i] == q) {
          out.write(q);
          i++;
          break;
        } else if (s[i] == '\n') {
          out.write('\n');
          i++;
          break;
        }
        if (!isRaw && s[i] == r'$' && i + 1 < s.length && s[i + 1] == '{') {
          out.write('xx');
          i += 2;
          var braceDepth = 1;
          while (i < s.length && braceDepth > 0) {
            final ch = s[i];
            if (ch == '{') braceDepth++;
            if (ch == '}') braceDepth--;
            out.write(ch == '\n' ? '\n' : 'x');
            i++;
          }
          continue;
        }
        final ch = s[i];
        out.write(
          ch == '\n'
              ? '\n'
              : (ch == ' ' || ch == '\t' || ch == '\r')
              ? ' '
              : 'x',
        );
        i++;
      }
      continue;
    }
    out.write(c);
    i++;
  }
  return out.toString();
}

/// Index of the `)` that closes the `(` at [open] in masked source [s].
/// Returns -1 when it never closes.
int _closeOf(String s, int open) {
  var depth = 0;
  for (var i = open; i < s.length; i++) {
    final c = s[i];
    if (c == '(' || c == '[' || c == '{') depth++;
    if (c == ')' || c == ']' || c == '}') {
      depth--;
      if (depth == 0) return i;
    }
  }
  return -1;
}

bool _isBlankOrNull(String expr) {
  final trimmed = expr.trim();
  if (trimmed.isEmpty || trimmed == 'null') return true;
  return _blankString.hasMatch(trimmed);
}

/// True when a top-level argument of the call from [open] to [close] in masked
/// source [s] is `<name>: <non-empty, non-null expression>`.
bool _hasTopLevelNamedArg(String s, int open, int close, String name) {
  final argPat = RegExp('^\\s*$name\\s*:\\s*([\\s\\S]*)\$');
  var depth = 0;
  var argStart = open + 1;
  bool matches(int from, int to) {
    final m = argPat.firstMatch(s.substring(from, to));
    return m != null && !_isBlankOrNull(m.group(1)!);
  }

  for (var i = open + 1; i < close; i++) {
    final c = s[i];
    if (c == '(' || c == '[' || c == '{') depth++;
    if (c == ')' || c == ']' || c == '}') depth--;
    if (c == ',' && depth == 0) {
      if (matches(argStart, i)) return true;
      argStart = i + 1;
    }
  }
  return matches(argStart, close);
}

/// True when any call inside [chunk] to [callPat] carries a non-blank top-level
/// argument [argName].
bool _containsLabeledCall(String chunk, RegExp callPat, String argName) {
  for (final m in callPat.allMatches(chunk)) {
    final open = m.end - 1;
    final close = _closeOf(chunk, open);
    if (close < 0) continue;
    if (_hasTopLevelNamedArg(chunk, open, close, argName)) return true;
  }
  return false;
}

/// True when the widget starting at [pos] in masked source [s] is enclosed by
/// `Semantics(label: ...)`, `Tooltip(message: ...)`, or `ExcludeSemantics(`.
bool _hasEnclosingLabel(String s, int pos) {
  var depth = 0;
  for (var i = pos - 1; i >= 0; i--) {
    final c = s[i];
    if (c == ')' || c == ']' || c == '}') {
      depth++;
      continue;
    }
    if (c == '(' || c == '[' || c == '{') {
      if (depth > 0) {
        depth--;
        continue;
      }
      if (c != '(') continue;
      // Extract the identifier immediately preceding `(`.
      var end = i;
      while (end > 0 && (s[end - 1] == ' ' || s[end - 1] == '\n')) {
        end--;
      }
      var start = end;
      while (start > 0 && RegExp(r'\w').hasMatch(s[start - 1])) {
        start--;
      }
      final name = s.substring(start, end);
      if (name == 'ExcludeSemantics') return true;
      if (name == 'Semantics' || name == 'Tooltip') {
        final close = _closeOf(s, i);
        if (close > pos) {
          final arg = name == 'Semantics' ? 'label' : 'message';
          if (_hasTopLevelNamedArg(s, i, close, arg)) return true;
        }
      }
    }
  }
  return false;
}

/// Lines of [source] where an icon-only button has no tooltip or semantics
/// label.
List<int> _unnamedLines(String source) {
  final s = _maskCommentsAndStrings(source);
  final lines = <int>{};

  for (final m in _tooltipButtonCtor.allMatches(s)) {
    final open = m.end - 1;
    final close = _closeOf(s, open);
    if (close < 0) continue;
    if (_hasTopLevelNamedArg(s, open, close, 'tooltip')) continue;
    lines.add('\n'.allMatches(s.substring(0, m.start)).length + 1);
  }

  for (final m in _tappableButtonCtor.allMatches(s)) {
    final open = m.end - 1;
    final close = _closeOf(s, open);
    if (close < 0) continue;
    final body = s.substring(open, close + 1);
    if (_childrenArg.hasMatch(body)) continue;
    if (!_iconCall.hasMatch(body)) continue;
    if (_visibleTextCall.hasMatch(body)) continue;
    if (_excludeSemanticsCall.hasMatch(body)) continue;
    final hasSemanticLabel = _semanticLabelArg
        .allMatches(body)
        .any((sm) => !_isBlankOrNull(sm.group(1)!));
    if (hasSemanticLabel) continue;
    if (_containsLabeledCall(body, _semanticsCall, 'label')) continue;
    if (_containsLabeledCall(body, _tooltipCall, 'message')) continue;
    if (_hasEnclosingLabel(s, m.start)) continue;
    lines.add('\n'.allMatches(s.substring(0, m.start)).length + 1);
  }

  return lines.toList()..sort();
}

void main() {
  test('every icon-only button under lib/ has a tooltip or semantics label', () {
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
          'Unnamed icon-only button (add tooltip: or Semantics(label: ...))\n'
          '${missing.join('\n')}',
    );
  });

  test('the guard catches unlabeled buttons and rejects empty tooltips', () {
    expect(
      _unnamedLines('IconButton(onPressed: f, icon: const Icon(Icons.add))'),
      <int>[1],
    );
    expect(
      _unnamedLines('IconButton.filled(onPressed: f, icon: Icon(Icons.add))'),
      <int>[1],
    );
    expect(
      _unnamedLines(
        'IconButton.filledTonal(onPressed: f, icon: Icon(Icons.add))',
      ),
      <int>[1],
    );
    expect(
      _unnamedLines('IconButton.outlined(onPressed: f, icon: Icon(Icons.add))'),
      <int>[1],
    );
    expect(
      _unnamedLines(
        "IconButton(tooltip: '', onPressed: f, icon: Icon(Icons.add))",
      ),
      <int>[1],
    );
    expect(
      _unnamedLines(
        "IconButton(tooltip: '   ', onPressed: f, icon: Icon(Icons.add))",
      ),
      <int>[1],
    );
    expect(
      _unnamedLines(
        'IconButton(tooltip: null, onPressed: f, icon: Icon(Icons.add))',
      ),
      <int>[1],
    );
    expect(
      _unnamedLines(
        'IconButton('
        'onPressed: f, '
        'icon: Tooltip(message: l.a, child: Icon(Icons.add)))',
      ),
      <int>[1],
    );
    expect(
      _unnamedLines(
        'FloatingActionButton(onPressed: f, child: Icon(Icons.add))',
      ),
      <int>[1],
    );
    expect(
      _unnamedLines(
        'FloatingActionButton.small(onPressed: f, child: Icon(Icons.add))',
      ),
      <int>[1],
    );
    expect(
      _unnamedLines('PopupMenuButton<int>(itemBuilder: b)'),
      <int>[1],
    );
    expect(
      _unnamedLines('InkWell(onTap: f, child: Icon(Icons.close))'),
      <int>[1],
    );
    expect(
      _unnamedLines(
        "InkWell(onTap: f, child: Icon(Icons.close, semanticLabel: ''))",
      ),
      <int>[1],
    );
    expect(
      _unnamedLines('ZadPressable(onPressed: f, child: Icon(Icons.close))'),
      <int>[1],
    );
    expect(
      _unnamedLines('FilledButton(onPressed: f, child: Icon(Icons.add))'),
      <int>[1],
    );
    expect(
      _unnamedLines(
        'Semantics(button: true, '
        'child: InkWell(onTap: f, child: Icon(Icons.close)))',
      ),
      <int>[1],
    );
  });

  test('the guard allows named buttons, non-buttons, and comments', () {
    const ok = '''
// IconButton(onPressed: f, icon: Icon(Icons.add))
const sample = 'PopupMenuButton<int>(itemBuilder: b)';
final style = IconButton.styleFrom(minimumSize: const Size(44, 44));
final a = IconButton(
  /* (, */
  tooltip: l.add,
  onPressed: f,
  icon: const Icon(Icons.add),
);
final b = FloatingActionButton(
  tooltip: l.add,
  onPressed: f,
  child: const Icon(Icons.add),
);
final c = FloatingActionButton.extended(
  onPressed: f,
  icon: const Icon(Icons.add),
  label: Text(l.add),
);
final d = PopupMenuButton<int>(
  tooltip: l.more,
  itemBuilder: builder,
);
final e = InkWell(
  onTap: f,
  child: Icon(Icons.close, semanticLabel: l.close),
);
final g = Semantics(
  label: l.close,
  child: InkWell(onTap: f, child: const Icon(Icons.close)),
);
final h = Tooltip(
  message: l.close,
  child: InkWell(onTap: f, child: const Icon(Icons.close)),
);
final j = ZadPressable(
  semanticLabel: l.close,
  onPressed: f,
  child: const Icon(Icons.close),
);
final k = InkWell(
  onTap: f,
  child: Row(children: <Widget>[const Icon(Icons.star), _Title()]),
);
''';
    expect(_unnamedLines(ok), isEmpty);
  });
}
