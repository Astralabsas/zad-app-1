/// Per-row highlight requests from the agent's `app_command`
/// (`action: 'highlight'`, `highlight_name: '...'`): the router stores the
/// target here before opening the destination screen, and the screen takes and
/// clears it once on arrival.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A pending highlight request for one `screen` wire name and item `name`.
typedef HighlightTarget = ({String screen, String name});

/// Default duration a matched row stays highlighted before fading cleanly.
const Duration kRowHighlightDuration = Duration(milliseconds: 2400);

/// Holds the pending per-row highlight request across navigation.
class PendingHighlight extends Notifier<HighlightTarget?> {
  @override
  HighlightTarget? build() => null;

  /// Requests highlighting [name] on [screen]; ignores blank names.
  void ask(String screen, String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    state = (screen: screen, name: trimmed);
  }

  /// Returns and clears the pending name once when [screen] matches.
  String? take(String screen) {
    final current = state;
    if (current == null || current.screen != screen) return null;
    state = null;
    return current.name;
  }

  /// Returns and clears the pending name once when any of [screens] matches.
  String? takeAny(Set<String> screens) {
    final current = state;
    if (current == null || !screens.contains(current.screen)) return null;
    state = null;
    return current.name;
  }

  /// Clears any pending highlight request.
  void clear() => state = null;
}

/// The pending per-row highlight request.
final NotifierProvider<PendingHighlight, HighlightTarget?>
pendingHighlightProvider = NotifierProvider<PendingHighlight, HighlightTarget?>(
  PendingHighlight.new,
);

final RegExp _diacritics = RegExp(r'[\u064B-\u065F\u0670]');
final RegExp _spaces = RegExp(r'\s+');

String _normalizeName(String raw) {
  final folded = raw
      .trim()
      .toLowerCase()
      .replaceAll(_diacritics, '')
      .replaceAll('\u0622', '\u0627')
      .replaceAll('\u0623', '\u0627')
      .replaceAll('\u0625', '\u0627')
      .replaceAll('\u0629', '\u0647')
      .replaceAll('\u0649', '\u064A')
      .replaceAll(_spaces, ' ');
  return folded;
}

/// True when [candidate] matches the requested highlight [query], tolerant of
/// case, extra whitespace, and Arabic orthographic variants.
bool matchesHighlightName(String candidate, String query) {
  final a = _normalizeName(candidate);
  final b = _normalizeName(query);
  if (a.isEmpty || b.isEmpty) return false;
  return a == b || a.contains(b) || b.contains(a);
}
