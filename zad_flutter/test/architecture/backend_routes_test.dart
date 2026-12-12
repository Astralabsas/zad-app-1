// The emulator backend check (integration_test/backend_check_test.dart) is
// READ ONLY against the real server. This keeps its route list to screens
// that only show data, and every screen route wired to an opener. The button
// walk that follows it must reach every one of them.

import 'package:flutter_test/flutter_test.dart';

import '../support/backend_routes.dart';
import '../support/backend_walk.dart';
import '../support/button_walk_screens.dart';

void main() {
  test('every route name is unique and none looks like a write', () {
    final names = backendRoutes.map((r) => r.name).toList();
    expect(names.toSet().length, names.length);
    for (final name in names) {
      final parts = name.split('_');
      for (final word in backendForbiddenWords) {
        expect(
          parts.contains(word) || name.contains(word),
          isFalse,
          reason: 'route "$name" looks like a write ("$word")',
        );
      }
    }
  });

  test('covers the screens the owner asked for', () {
    final names = backendRoutes.map((r) => r.name).toSet();
    for (final need in <String>[
      'home',
      'inventory',
      'money',
      'glucose',
      'pharmacy',
      'chef',
      'memory',
      'settings',
      'store_nearby',
    ]) {
      expect(names, contains(need));
    }
  });

  test('every screen route has an opener and nothing else has one', () {
    final screens = backendRoutes
        .where((r) => r.kind == BackendRouteKind.screen)
        .map((r) => r.name)
        .toSet();
    expect(backendOpeners.keys.toSet(), screens);
  });

  test('the button walk reaches every route of the first walk', () {
    final targets = buttonWalkTargets();
    for (final r in backendRoutes) {
      expect(
        targets,
        contains(r.name),
        reason: 'button walk skips route "${r.name}"',
      );
    }
  });
}
