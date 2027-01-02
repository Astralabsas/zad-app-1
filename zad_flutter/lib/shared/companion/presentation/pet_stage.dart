/// Where رفيق زاد may stand. It floats over the whole app (owner, 2026-12-04:
/// on every screen, not Home only), so this says when it has a stage: the
/// signed-in app is up, nothing modal or full-screen is over it, and the page
/// on top has not asked for the room.
library;

import 'dart:async';

import 'package:flutter/material.dart';

/// What the app tells the floating pet. One per app (`petStageProvider`).
class PetStage extends ChangeNotifier {
  /// Watches the app's routes; give it to `MaterialApp.navigatorObservers`.
  late final NavigatorObserver observer = _StageObserver(this);

  final List<Route<dynamic>> _routes = <Route<dynamic>>[];
  final Set<Route<dynamic>> _declined = <Route<dynamic>>{};
  int _shells = 0;
  bool _drawerOpen = false;
  bool _pending = false;
  bool _disposed = false;

  /// True while a page is being read down.
  final ValueNotifier<bool> reading = ValueNotifier<bool>(false);

  /// The height the bar gives the resting pet's bubble, above itself.
  final ValueNotifier<double> room = ValueNotifier<double>(0);

  /// Sets [room]; a late word from a pet already gone is dropped.
  void setRoom(double height) {
    if (!_disposed) room.value = height;
  }

  /// The shell's tabs are the page on top: its bar, and the lane in it.
  bool get onShell => _routes.whereType<PageRoute<dynamic>>().length <= 1;

  /// The signed-in app is up, whatever is over it.
  bool get mounted => _shells > 0;

  /// The pet may be seen: a plain page on top, the drawer shut.
  bool get clear {
    if (!mounted || _drawerOpen) return false;
    if (_routes.isEmpty) return true;
    final top = _routes.last;
    // A sheet, a dialog or a menu: it would stand on their buttons.
    if (top is! PageRoute<dynamic>) return false;
    // The games open as full-screen dialogs.
    return !top.fullscreenDialog && !_declined.contains(top);
  }

  /// The side drawer opened or shut; it is not a route.
  void drawer({required bool open}) {
    _drawerOpen = open;
    _changed();
  }

  void _shell(int by) {
    _shells += by;
    if (_shells == 0) _drawerOpen = false;
    _changed();
  }

  void _decline(Route<dynamic> route, {required bool on}) {
    if (on ? _declined.add(route) : _declined.remove(route)) _changed();
  }

  void _route(void Function(List<Route<dynamic>>) change) {
    change(_routes);
    // A new page starts at rest.
    reading.value = false;
    _changed();
  }

  // After the frame: all of these arrive in the middle of a build.
  void _changed() {
    if (_pending || _disposed) return;
    _pending = true;
    scheduleMicrotask(() {
      _pending = false;
      if (!_disposed) notifyListeners();
    });
  }

  @override
  void dispose() {
    _disposed = true;
    reading.dispose();
    room.dispose();
    super.dispose();
  }
}

class _StageObserver extends NavigatorObserver {
  new(this.stage);

  final PetStage stage;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      stage._route((r) => r.add(route));

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      stage._route((r) => r.remove(route));

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      stage._route((r) => r.remove(route));

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) =>
      stage._route((r) {
        final at = oldRoute == null ? -1 : r.indexOf(oldRoute);
        if (newRoute == null) return;
        if (at < 0) {
          r.add(newRoute);
        } else {
          r[at] = newRoute;
        }
      });
}

/// Says the signed-in app is up for as long as [child] is mounted.
class PetStageShell extends StatefulWidget {
  /// Wraps the app's shell.
  const new({required this.stage, required this.child, super.key});

  /// Whom to tell.
  final PetStage stage;

  /// The shell.
  final Widget child;

  @override
  State<PetStageShell> createState() => _PetStageShellState();
}

class _PetStageShellState extends State<PetStageShell> {
  @override
  void initState() {
    super.initState();
    widget.stage._shell(1);
  }

  @override
  void dispose() {
    widget.stage._shell(-1);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// A page that keeps the floating pet off itself: its bottom edge is a
/// composer or a shutter.
class PetFreePage extends StatefulWidget {
  /// Wraps the page.
  const new({required this.stage, required this.child, super.key});

  /// Whom to tell.
  final PetStage stage;

  /// The page.
  final Widget child;

  @override
  State<PetFreePage> createState() => _PetFreePageState();
}

class _PetFreePageState extends State<PetFreePage> {
  Route<dynamic>? _route;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route == _route) return;
    if (_route != null) widget.stage._decline(_route!, on: false);
    _route = route;
    if (route != null) widget.stage._decline(route, on: true);
  }

  @override
  void dispose() {
    if (_route != null) widget.stage._decline(_route!, on: false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
