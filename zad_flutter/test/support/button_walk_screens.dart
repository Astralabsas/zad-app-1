// The screens of the button walk (button_walk.dart): every entry of
// backendRoutes, every section of Home's grid and every drawer entry, each
// target once. Kept apart from button_walk.dart so that file stays free of the
// app and can be tried on a toy app.

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/app/places_offers_screen.dart';
import 'package:zad/app/shell/zad_bottom_nav_bar.dart';
import 'package:zad/app/shell/zad_chrome.dart';
import 'package:zad/app/zad_shell.dart';
import 'package:zad/features/home/presentation/sections_grid.dart';

import 'backend_routes.dart';
import 'backend_walk.dart';
import 'button_walk.dart';

/// Route names of backendRoutes that open the same target as a section or
/// drawer id, so the target is walked once.
const Map<String, String> buttonTargetAlias = <String, String>{
  'store_offers': 'offers',
  'store_prices': 'prices',
  'brain_hub': 'assistant',
  'money': 'budget',
};

/// The targets of the walk with the name each is reported under, in order,
/// without the openers (so a unit test can count them).
List<String> buttonWalkTargets() {
  final out = <String>[];
  final seen = <String>{};
  void add(String key, String name) {
    if (seen.add(key)) out.add(name);
  }

  for (final r in backendRoutes) {
    add(buttonTargetAlias[r.name] ?? r.name, r.name);
  }
  for (final s in zadSections) {
    add(s.id, s.id);
  }
  for (final d in zadDrawerEntries) {
    add(d.id, d.id);
  }
  return out;
}

/// The screens, openers bound to the shell shown by [tester].
List<ButtonScreen> buttonWalkScreens(WidgetTester tester) {
  BuildContext shell() =>
      tester.element(find.byType(ZadShell, skipOffstage: false).first);

  void fire(FutureOr<void> Function(BuildContext) open) {
    final r = open(shell());
    // Its future ends when the page is closed: do not wait for it.
    if (r is Future<void>) unawaited(r.catchError((Object _) {}));
  }

  final out = <ButtonScreen>[];
  final seen = <String>{};
  void add(String key, ButtonScreen s) {
    if (seen.add(key)) out.add(s);
  }

  for (final r in backendRoutes) {
    final key = buttonTargetAlias[r.name] ?? r.name;
    if (r.kind == BackendRouteKind.tab) {
      add(
        key,
        ButtonScreen(r.name, () {
          tester
              .widget<ZadBottomNavBar>(find.byType(ZadBottomNavBar))
              .onNavigate(backendTabs[r.name]!);
        }, isTab: true),
      );
    } else {
      add(key, ButtonScreen(r.name, () => fire(backendOpeners[r.name]!)));
    }
  }
  for (final s in zadSections) {
    add(s.id, ButtonScreen(s.id, () => fire(s.open)));
  }
  for (final d in zadDrawerEntries) {
    if (d.id == 'deals') {
      add(
        d.id,
        ButtonScreen(
          d.id,
          () => fire((c) => showPlacesOffers(c, PlacesOffersSection.offers)),
        ),
      );
    }
  }
  return out;
}

/// The walk configured for the real shell: the bottom bar (the mic orb) is
/// never pressed and the header only on Home.
ButtonWalk shellButtonWalk(
  WidgetTester tester,
  Future<void> Function(String name) capture,
  void Function(String line) log,
) => ButtonWalk(
  tester,
  capture,
  log,
  noPressAncestors: const <Type>[ZadBottomNavBar],
  homeOnlyAncestors: const <Type>[ZadTopHeader],
);
