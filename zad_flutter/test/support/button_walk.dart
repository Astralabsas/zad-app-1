// The button walk: phase two of integration_test/backend_check_test.dart. After
// the read-only walk has opened every screen, this one presses the buttons a
// customer would, against the real backend with the QA account, and reports
// the ones that do nothing (DEAD), throw (ERROR) or overflow (OVERFLOW).
//
// SAFETY, the core rule (the list is test/support/button_deny.dart, kept
// honest by test/architecture/button_walk_safety_test.dart):
//  - a button whose label holds a deny word (save, delete, buy, send, sign
//    out, camera, mic, share, amazon...) or that has no label is SKIPPED,
//    never pressed;
//  - a row that holds a switch, checkbox, radio, slider or text field is
//    SKIPPED (pressing it would write a setting or open the keyboard);
//  - the bottom bar (the mic orb) is never pressed, and the header only on
//    Home;
//  - screens in buttonLookOnlyScreens are photographed, not pressed;
//  - whatever a press opens (sheet, dialog, drawer) is photographed and then
//    closed from outside, WITHOUT pressing anything inside it;
//  - text is never typed.
//
// Output (read by .github/scripts/backend_check.sh):
//   ZADBUTTON|<OK|DEAD|ERROR|OVERFLOW|SKIPPED>|<screen>|<label>|<note>
// and «ZADSHOT|name» for every ERROR, DEAD and opened sheet. Never throws for
// a screen: it records it. It never reports a secret: an error is its type
// and a short first line.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'button_deny.dart';

/// One screen of the button walk.
class ButtonScreen {
  /// Creates a screen. [open] opens it (idempotent for a tab).
  const new(this.name, this.open, {this.isTab = false});

  /// ASCII name for the summary and the picture names.
  final String name;

  /// Opens it from the shell.
  final FutureOr<void> Function() open;

  /// A tab of the shell: opened again after every press.
  final bool isTab;
}

/// One line of the report.
class ButtonRow {
  /// Creates a row.
  const new(this.status, this.screen, this.label, this.note);

  /// OK, DEAD, ERROR, OVERFLOW or SKIPPED.
  final String status;

  /// The screen name.
  final String screen;

  /// What the button says.
  final String label;

  /// Why, or what happened.
  final String note;

  /// The line the CI script greps.
  String get line => 'ZADBUTTON|$status|$screen|$label|$note';
}

class _Candidate {
  const new(
    this.element,
    this.label,
    this.press,
    this.unsafe, {
    this.selected = false,
  });

  final Element element;
  final String label;
  final void Function() press;

  /// Why it must not be pressed, or null.
  final String? unsafe;

  /// The choice already in force: pressing it again rightly changes nothing.
  final bool selected;
}

/// Presses the buttons of the screens given to `run`.
class ButtonWalk {
  /// [capture] makes a picture under an ASCII name; [log] prints a line.
  new(
    this.tester,
    this.capture,
    this.log, {
    this.budget = const Duration(minutes: 16),
    this.maxScreenDuration = const Duration(seconds: 80),
    this.maxTapsPerScreen = 30,
    this.maxShots = 50,
    this.noPressAncestors = const <Type>[],
    this.homeOnlyAncestors = const <Type>[],
    this.homeScreen = 'home',
    this.settleFrames = 4,
  });

  final WidgetTester tester;
  final Future<void> Function(String name) capture;
  final void Function(String line) log;

  /// Time for the whole phase.
  final Duration budget;

  /// Maximum time spent on a single screen before moving on.
  final Duration maxScreenDuration;

  /// Presses per screen, then it says it capped.
  final int maxTapsPerScreen;

  /// Pictures for the whole phase.
  final int maxShots;

  /// Widgets whose subtree is never pressed (the bottom bar).
  final List<Type> noPressAncestors;

  /// Widgets whose subtree is pressed only on [homeScreen] (the header).
  final List<Type> homeOnlyAncestors;

  /// The screen that owns the header.
  final String homeScreen;

  /// Frames of 200 ms after a press.
  final int settleFrames;

  /// Every row, in order.
  final List<ButtonRow> rows = <ButtonRow>[];

  final List<String> _errors = <String>[];
  final Stopwatch _clock = Stopwatch();
  int _shots = 0;

  void _emit(String status, String screen, String label, String note) {
    String clean(String s) => s.replaceAll('|', '/').replaceAll('\n', ' ');
    final row = ButtonRow(status, clean(screen), clean(label), clean(note));
    rows.add(row);
    log(row.line);
  }

  Future<void> _settle([int? frames]) async {
    // Never pumpAndSettle: the scenes loop for ever.
    for (var i = 0; i < (frames ?? settleFrames); i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  NavigatorState? get _navOrNull {
    final f = find.byType(Navigator, skipOffstage: false);
    if (f.evaluate().isEmpty) return null;
    return tester.state<NavigatorState>(f.first);
  }

  Route<dynamic>? _top() {
    final nav = _navOrNull;
    if (nav == null) return null;
    Route<dynamic>? top;
    nav.popUntil((r) {
      top ??= r;
      return true;
    });
    return top;
  }

  void _closeDrawers() {
    for (final e in find.byType(Scaffold, skipOffstage: false).evaluate()) {
      final s = (e as StatefulElement).state as ScaffoldState;
      if (s.isDrawerOpen) s.closeDrawer();
      if (s.isEndDrawerOpen) s.closeEndDrawer();
    }
  }

  Future<void> _returnToShell() async {
    _closeDrawers();
    final nav = _navOrNull;
    if (nav != null) {
      nav.popUntil((r) => r.isFirst);
    }
    await _settle(3);
  }

  /// What a customer can read now: the texts, joined.
  int _texts() {
    final b = StringBuffer();
    for (final w in tester.widgetList<Text>(find.byType(Text))) {
      b
        ..write(w.data ?? w.textSpan?.toPlainText() ?? '')
        ..write('\u0001');
    }
    // A choice that only moves a tick or a highlight changes no words.
    for (final w in tester.widgetList<Icon>(find.byType(Icon))) {
      b.write('${w.icon?.codePoint},');
    }
    for (final w in tester.widgetList<Semantics>(find.byType(Semantics))) {
      b.write('${w.properties.selected},${w.properties.checked},');
    }
    return b.toString().hashCode;
  }

  bool get _drawerOpen => find.byType(Drawer).evaluate().isNotEmpty;

  Future<void> _dismissOverlays() async {
    for (var i = 0; i < 3; i++) {
      await _settle(2);
      final close = <Finder>[
        find.text('مش دلوقتي'),
        find.text('تخطي'),
      ].where((f) => f.hitTestable().evaluate().isNotEmpty);
      if (close.isEmpty) return;
      await tester.tap(close.first.hitTestable().first, warnIfMissed: false);
    }
  }

  // ── collecting ─────────────────────────────────────────────────────────

  static const Set<Type> _unsafeInside = <Type>{
    Switch,
    Checkbox,
    Radio,
    Slider,
    TextField,
    TextFormField,
    Dismissible,
    DropdownButton,
    PopupMenuButton,
  };

  Size get _screen => tester.view.physicalSize / tester.view.devicePixelRatio;

  /// The visible buttons of the top route, outermost first.
  List<_Candidate> _collect(String screen) {
    final found = <_Candidate>[];
    final seen = <String>{};
    final screenRect = Offset.zero & _screen;

    final finder = find.byWidgetPredicate(
      (w) =>
          w is ButtonStyleButton ||
          w is IconButton ||
          w is InkWell ||
          w is GestureDetector ||
          w is ListTile ||
          w is ActionChip ||
          w is FilterChip ||
          w is ChoiceChip ||
          w.runtimeType.toString() == 'ZadPressable',
    );
    for (final e in finder.evaluate()) {
      final w = e.widget;
      void Function()? press;
      if (w is ButtonStyleButton) {
        press = w.onPressed;
      } else if (w is IconButton) {
        press = w.onPressed;
      } else if (w is InkWell) {
        press = w.onTap;
      } else if (w is GestureDetector) {
        press = w.onTap;
      } else if (w is ListTile) {
        press = w.onTap;
      } else if (w is ActionChip) {
        press = w.onPressed;
      } else if (w is FilterChip) {
        final f = w.onSelected;
        if (f != null) press = () => f(!w.selected);
      } else if (w is ChoiceChip) {
        final f = w.onSelected;
        if (f != null) press = () => f(true);
      } else {
        press = (w as dynamic).onPressed as void Function()?;
      }
      if (press == null) continue;
      final ro = e.renderObject;
      if (ro is! RenderBox || !ro.attached || !ro.hasSize) continue;
      if (ro.size.isEmpty) continue;
      final rect = ro.localToGlobal(Offset.zero) & ro.size;
      if (!rect.overlaps(screenRect)) continue;

      var skipAncestor = false;
      var homeChrome = false;
      e.visitAncestorElements((a) {
        final t = a.widget.runtimeType;
        if (noPressAncestors.contains(t)) skipAncestor = true;
        // The ink inside a Material button is that same button: counted alone
        // it has no tooltip, and read as «an icon without a label».
        // A row or a chip may hold a second button, so there only the ink goes.
        final outer = a.widget;
        if (outer is ButtonStyleButton ||
            outer is IconButton ||
            (w is InkWell && (outer is ListTile || outer is RawChip))) {
          skipAncestor = true;
        }
        if (homeOnlyAncestors.contains(t)) homeChrome = true;
        return !skipAncestor;
      });
      if (skipAncestor) continue;

      final info = _Info();
      _read(e, info, 0);
      if (w is IconButton && (w.tooltip ?? '').isNotEmpty) {
        info.texts.insert(0, w.tooltip!);
      }
      var label = info.texts.join(' ').trim();
      if (label.isEmpty && info.icons.isNotEmpty) {
        label = 'icon:${info.icons.first}';
      }
      String? unsafe;
      if (label.isEmpty) {
        unsafe = 'no label';
      } else if (info.texts.length > 12) {
        unsafe = 'large container';
      } else if (info.unsafeChild != null) {
        unsafe = 'holds ${info.unsafeChild}';
      } else if (buttonDenied(label) != null) {
        unsafe = 'deny word "${buttonDenied(label)}"';
      } else if (buttonIsBack(label)) {
        unsafe = 'back/close';
      } else if (label.startsWith('icon:') && !_safeIcon(info.icons)) {
        unsafe = 'icon without a label';
      } else if (screen == 'profile' &&
          !homeChrome &&
          label.runes.length == 1) {
        unsafe = 'avatar picker';
      }
      if (homeChrome) {
        // The header is walked on Home only: a marker the loop checks.
        label = 'header: $label';
      }
      if (label.length > 60) label = label.substring(0, 60);
      final key = label;
      if (!seen.add(key)) continue;
      found.add(
        _Candidate(
          e,
          label,
          press,
          unsafe,
          selected:
              info.selected ||
              (w is ChoiceChip && w.selected) ||
              (w is FilterChip && w.selected),
        ),
      );
    }
    return found;
  }

  bool _safeIcon(List<String> icons) => icons.any(
    (i) =>
        i == Icons.menu.codePoint.toString() ||
        i == Icons.menu_rounded.codePoint.toString() ||
        i == Icons.notifications_none_rounded.codePoint.toString() ||
        i == Icons.notifications_rounded.codePoint.toString() ||
        i == Icons.notifications.codePoint.toString(),
  );

  void _read(Element e, _Info info, int depth) {
    if (depth > 40 || info.texts.length > 12) return;
    final w = e.widget;
    if (w is Text) {
      final t = (w.data ?? w.textSpan?.toPlainText() ?? '').trim();
      if (t.isNotEmpty) info.texts.add(t);
    } else if (w is Icon && w.icon != null) {
      info.icons.add(w.icon!.codePoint.toString());
    } else if (w is Tooltip && (w.message ?? '').isNotEmpty) {
      info.texts.add(w.message!);
    } else if (w is Semantics) {
      if (w.properties.selected ?? false) info.selected = true;
      final label = w.properties.label ?? '';
      if (label.isNotEmpty) info.texts.add(label);
    } else if (_unsafeInside.contains(w.runtimeType)) {
      info.unsafeChild ??= w.runtimeType.toString();
    }
    e.visitChildren((c) => _read(c, info, depth + 1));
  }

  // ── pressing ───────────────────────────────────────────────────────────

  Future<void> _shot(String screen) async {
    if (_shots >= maxShots) return;
    _shots++;
    final name = 'btn_${screen}_$_shots'.replaceAll(
      RegExp('[^A-Za-z0-9_-]'),
      '',
    );
    await capture(name);
    _lastShot = name;
  }

  String _lastShot = '';

  Future<void> _closeAbove(Route<dynamic> base) async {
    _closeDrawers();
    for (var i = 0; i < 6; i++) {
      final nav = _navOrNull;
      final top = _top();
      if (nav == null || top == null || !nav.canPop()) break;
      if (identical(top, base) && !_drawerOpen) break;
      nav.pop();
      await _settle(2);
    }
    _closeDrawers();
  }

  Future<void> _press(String screen, _Candidate c) async {
    _errors.clear();
    _lastShot = '';
    // A message still up from the last press would hide this one's.
    for (final e in find.byType(ScaffoldMessenger).evaluate()) {
      ((e as StatefulElement).state as ScaffoldMessengerState)
          .removeCurrentSnackBar();
    }
    await _settle(1);
    final before = _texts();
    final topBefore = _top();
    final drawerBefore = _drawerOpen;
    try {
      runZonedGuarded(c.press, (e, _) {
        _errors.add(e.runtimeType.toString());
      });
    } on Object catch (e) {
      _errors.add(e.runtimeType.toString());
    }
    await _settle();
    var topAfter = _top();
    var changed =
        !identical(topAfter, topBefore) ||
        _drawerOpen != drawerBefore ||
        _texts() != before;
    if (!changed && _errors.isEmpty) {
      // A slow answer: wait once more before calling it dead.
      await _settle(settleFrames);
      topAfter = _top();
      changed =
          !identical(topAfter, topBefore) ||
          _drawerOpen != drawerBefore ||
          _texts() != before;
    }
    final pushed = !identical(topAfter, topBefore);
    final opened = pushed || _drawerOpen != drawerBefore;
    final overflow = _errors.where((m) => m.contains('overflowed')).toList();
    final errors = _errors.where((m) => !m.contains('overflowed')).toList();

    if (errors.isNotEmpty) {
      await _shot(screen);
      final first = errors.first;
      _emit('ERROR', screen, c.label, _cut(first, _lastShot));
    } else if (overflow.isNotEmpty) {
      await _shot(screen);
      _emit('OVERFLOW', screen, c.label, _cut(overflow.first, _lastShot));
    } else if (!changed && c.selected) {
      _emit('OK', screen, c.label, 'already selected');
    } else if (!changed) {
      await _shot(screen);
      _emit('DEAD', screen, c.label, 'nothing changed. $_lastShot');
    } else if (opened) {
      final isPage = pushed && topAfter is PageRoute;
      final kind = isPage ? 'page' : 'sheet/dialog/drawer';
      if (!isPage) await _shot(screen);
      _emit('OK', screen, c.label, 'opened $kind. $_lastShot');
    } else {
      _emit('OK', screen, c.label, 'content changed');
    }
  }

  String _cut(String msg, String shot) {
    final m = msg.length > 110 ? msg.substring(0, 110) : msg;
    return '$m. $shot';
  }

  /// Walks one screen. Never throws.
  Future<void> runScreen(ButtonScreen s) async {
    if (_clock.elapsed > budget) {
      _emit('SKIPPED', s.name, '-', 'time budget reached');
      return;
    }
    if (buttonLookOnlyScreens.contains(s.name)) {
      _emit(
        'SKIPPED',
        s.name,
        '-',
        'look-only screen: its buttons ask, play or buy',
      );
      return;
    }
    final screenClock = Stopwatch()..start();
    try {
      // The last screen or drawer may still be open: back to the shell first,
      // or the opener finds no on-stage shell.
      await _returnToShell();
      await s.open();
      await _settle(6);
      await _dismissOverlays();
      var base = _top();
      if (base == null) {
        _emit('ERROR', s.name, '-', 'no route');
        return;
      }
      final done = <String>{};
      var taps = 0;
      var capped = false;
      for (var step = 0; step < 8 && !capped; step++) {
        final cands = _collect(s.name)
            .where((c) => !done.contains(c.label))
            .toList();
        for (final c in cands) {
          if (_clock.elapsed > budget) {
            _emit('SKIPPED', s.name, '-', 'time budget reached');
            capped = true;
            break;
          }
          if (screenClock.elapsed > maxScreenDuration) {
            _emit('SKIPPED', s.name, '-', 'screen time limit reached');
            capped = true;
            break;
          }
          done.add(c.label);
          if (c.label.startsWith('header: ') && s.name != homeScreen) {
            continue;
          }
          if (c.unsafe != null) {
            _emit('SKIPPED', s.name, c.label, c.unsafe!);
            continue;
          }
          if (taps >= maxTapsPerScreen) {
            _emit(
              'SKIPPED',
              s.name,
              '-',
              'capped at $maxTapsPerScreen presses',
            );
            capped = true;
            break;
          }
          // Fresh from the tree: an old one may have been rebuilt away.
          final fresh = _collect(s.name).where((f) => f.label == c.label);
          if (fresh.isEmpty || fresh.first.unsafe != null) continue;
          taps++;
          await _press(s.name, fresh.first);
          await _closeAbove(base!);
          if (!identical(_top(), base)) {
            // The press closed the screen itself: open it again.
            _closeDrawers();
            await s.open();
            await _settle(5);
            base = _top() ?? base;
          } else if (s.isTab) {
            await s.open();
            await _settle(1);
          }
        }
        if (capped || !_scrollDown()) break;
        await _settle(2);
      }
    } on Object catch (e) {
      final msg = '$e'.replaceAll('\n', ' ').replaceAll('|', '/');
      final short = msg.length > 160 ? msg.substring(0, 160) : msg;
      _emit('ERROR', s.name, '-', 'walk threw $short');
    } finally {
      screenClock.stop();
      await _returnToShell();
    }
  }

  /// Scrolls the biggest vertical list one page. False at the end.
  bool _scrollDown() {
    ScrollableState? best;
    var bestExtent = 0.0;
    for (final e in find.byType(Scrollable).evaluate()) {
      if (!(ModalRoute.of(e)?.isCurrent ?? true)) continue;
      final st = (e as StatefulElement).state as ScrollableState;
      final p = st.position;
      if (p.axis != Axis.vertical) continue;
      if (!p.hasViewportDimension ||
          !p.hasContentDimensions ||
          !p.hasPixels ||
          p.viewportDimension <= bestExtent) {
        continue;
      }
      best = st;
      bestExtent = p.viewportDimension;
    }
    if (best == null) return false;
    final p = best.position;
    if (p.pixels >= p.maxScrollExtent - 1) return false;
    final to = (p.pixels + p.viewportDimension * 0.8).clamp(
      0.0,
      p.maxScrollExtent,
    );
    p.jumpTo(to);
    return true;
  }

  /// Runs every screen in [screens], then prints the totals.
  Future<void> run(List<ButtonScreen> screens) async {
    final previous = FlutterError.onError;
    FlutterError.onError = (d) =>
        _errors.add(d.exceptionAsString().split('\n').first);
    _clock
      ..reset()
      ..start();
    try {
      for (final s in screens) {
        await runScreen(s);
      }
    } finally {
      FlutterError.onError = previous;
      _clock.stop();
    }
    final n = <String, int>{};
    for (final r in rows) {
      n[r.status] = (n[r.status] ?? 0) + 1;
    }
    final counts = n.entries.map((e) => '${e.key}=${e.value}').join(' ');
    log(
      'ZADBUTTON|TOTAL|all|${rows.length}|'
      '$counts in ${_clock.elapsed.inSeconds}s',
    );
  }
}

class _Info {
  final List<String> texts = <String>[];
  final List<String> icons = <String>[];
  String? unsafeChild;
  bool selected = false;
}
