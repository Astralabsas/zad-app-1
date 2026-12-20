// The walk behind integration_test/backend_check_test.dart: opens each of
// backendRoutes on the signed-in shell, photographs it and records pass/fail.
// Read only: it opens pages and scrolls nothing it could press. The only taps
// are on the first-run cards' «not now» / «skip». The buttons are pressed by
// the second phase, button_walk.dart.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/app/shell/four_tab_shell.dart';
import 'package:zad/app/shell/zad_bottom_nav_bar.dart';
import 'package:zad/app/zad_shell.dart';
import 'package:zad/shared/navigation/destinations.dart';
import 'package:zad/shared/navigation/zad_screens.dart';

import 'backend_routes.dart';

/// How to open a page (not a tab) of the walk.
typedef BackendOpener = FutureOr<void> Function(BuildContext shell);

/// The opener of every screen route, by route name. Keys must equal the
/// screen names of [backendRoutes] (checked by the unit test).
final Map<String, BackendOpener> backendOpeners = <String, BackendOpener>{
  'pantry': (c) => ZadScreens.showHouseholdSection(c, HouseholdSection.pantry),
  'pharmacy': (c) =>
      ZadScreens.showHouseholdSection(c, HouseholdSection.pharmacy),
  'chef': (c) => ZadScreens.showHouseholdSection(c, HouseholdSection.recipes),
  'glucose': (c) => ZadScreens.showGlucoseScreen(c),
  'memory': (c) => ZadScreens.showMemoryScreen(c),
  'settings': (c) => ZadScreens.showSettingsScreen(c),
  'store_nearby': (c) => ZadScreens.showNearbyStores(c),
  'store_offers': (c) => ZadScreens.showOffersScreen(c),
  'store_prices': (c) => ZadScreens.showPricesScreen(c),
  'notifications': (c) => ZadScreens.showNotificationCenter(c),
  'profile': (c) => ZadScreens.showProfileScreen(c),
  'brain_hub': (c) => ZadScreens.showBrainHub(c),
};

/// The bottom bar's tabs, by route name.
const Map<String, ZadNavDestination> backendTabs = <String, ZadNavDestination>{
  'home': ZadNavDestination.home,
  'money': ZadNavDestination.money,
  'inventory': ZadNavDestination.inventory,
  'family': ZadNavDestination.family,
};

/// One line of the summary.
class BackendResult {
  /// Creates a result.
  const new(this.name, {required this.passed, this.reason = ''});

  /// The route.
  final String name;

  /// Whether it opened with no framework error.
  final bool passed;

  /// Why not (never a secret: an error's type and a short first line).
  final String reason;
}

/// Walks [backendRoutes].
class BackendWalk {
  /// [capture] saves a screenshot under an ASCII name.
  new(this.tester, this.capture, {this.budget = const Duration(minutes: 6)});

  final WidgetTester tester;
  final Future<void> Function(String name) capture;

  /// Overall time budget for the read-only walk.
  final Duration budget;

  /// One result per route, in order.
  final List<BackendResult> results = <BackendResult>[];

  final List<String> _errors = <String>[];

  Future<void> _settle([int frames = 16]) async {
    // Never pumpAndSettle: the scenes loop for ever. Real time passes here,
    // which is what the server's answers need.
    for (var i = 0; i < frames; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
  }

  BuildContext get _shell =>
      tester.element(find.byType(ZadShell, skipOffstage: false).first);

  ZadFourTabBar get _bar => tester.widget<ZadFourTabBar>(
    find.byType(ZadFourTabBar, skipOffstage: false).first,
  );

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

  Future<void> _back() async {
    try {
      for (final e in find.byType(Scaffold, skipOffstage: false).evaluate()) {
        final s = (e as StatefulElement).state as ScaffoldState;
        if (s.isDrawerOpen) s.closeDrawer();
        if (s.isEndDrawerOpen) s.closeEndDrawer();
      }
      final shellFound = find.byType(ZadShell, skipOffstage: false);
      if (shellFound.evaluate().isNotEmpty) {
        Navigator.of(tester.element(shellFound.first))
            .popUntil((route) => route.isFirst);
      }
    } on Object catch (_) {}
    await _settle(3);
  }

  /// Runs every route. Never throws for a screen: it records it.
  Future<void> run() async {
    final previous = FlutterError.onError;
    FlutterError.onError = (d) =>
        _errors.add(d.exceptionAsString().split('\n').first);
    final clock = Stopwatch()..start();
    try {
      if (find.byType(ZadShell, skipOffstage: false).evaluate().isEmpty) {
        for (final r in backendRoutes) {
          results.add(
            BackendResult(r.name, passed: false, reason: 'shell not shown'),
          );
        }
        return;
      }
      await _settle();
      await _dismissOverlays();
      for (final route in backendRoutes) {
        if (clock.elapsed > budget) {
          results.add(
            BackendResult(
              route.name,
              passed: false,
              reason: 'time budget reached',
            ),
          );
          continue;
        }
        _errors.clear();
        var reason = '';
        try {
          if (route.kind == BackendRouteKind.tab) {
            _bar.onNavigate(backendTabs[route.name]!);
          } else {
            final opened = backendOpeners[route.name]!(_shell);
            // Its future ends when the page is closed: do not wait for it.
            if (opened is Future<void>) {
              unawaited(
                opened.catchError((Object e) {
                  _errors.add(e.runtimeType.toString());
                }),
              );
            }
          }
          await _settle();
          await _dismissOverlays();
          await capture(route.name);
        } on Object catch (e) {
          reason = e.runtimeType.toString();
        }
        if (reason.isEmpty && _errors.isNotEmpty) {
          final first = _errors.first;
          reason = first.length > 120 ? first.substring(0, 120) : first;
        }
        results.add(
          BackendResult(route.name, passed: reason.isEmpty, reason: reason),
        );
        await _back();
      }
    } finally {
      clock.stop();
      FlutterError.onError = previous;
    }
  }
}
