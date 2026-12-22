/// «شكل زاد»: the three looks from the Lg9v design; living is the default.
library;

import 'package:flutter/painting.dart';

/// The three looks the customer can pick in settings.
enum ZadLook {
  /// هادي: light and quiet.
  calm,

  /// فاخر: deep green and gold.
  luxe,

  /// بيت حي: warm cream and orange, with the house map (default, owner 22/12).
  living,
}

/// The look a new customer gets.
const ZadLook kDefaultZadLook = ZadLook.living;

/// Reads a saved look name; anything unknown falls back to [kDefaultZadLook].
ZadLook zadLookFromName(String? name) {
  return ZadLook.values.firstWhere(
    (l) => l.name == name,
    orElse: () => kDefaultZadLook,
  );
}

/// Colours of one look, taken from the Lg9v design.
class ZadLookTokens {
  /// All colours of one look.
  const new({
    required this.bg,
    required this.card,
    required this.ink,
    required this.dim,
    required this.line,
    required this.accent,
    required this.onAccent,
    required this.soft,
    required this.budgetGradient,
    required this.budgetInk,
    required this.budgetBar,
    required this.budgetButton,
    required this.budgetButtonInk,
  });

  /// Screen background.
  final Color bg;

  /// Card surface.
  final Color card;

  /// Main text.
  final Color ink;

  /// Secondary text.
  final Color dim;

  /// Dividers.
  final Color line;

  /// Buttons and highlights.
  final Color accent;

  /// Text on [accent].
  final Color onAccent;

  /// Soft fill behind tiles and secondary buttons.
  final Color soft;

  /// Budget card gradient stops.
  final List<Color> budgetGradient;

  /// Text on the budget card.
  final Color budgetInk;

  /// Budget progress fill.
  final Color budgetBar;

  /// Main button on the budget card.
  final Color budgetButton;

  /// Text on [budgetButton].
  final Color budgetButtonInk;

  /// True for the dark looks.
  bool get isDark => bg.computeLuminance() < 0.2;

  /// The budget card background.
  LinearGradient get budgetFill => LinearGradient(
    colors: budgetGradient,
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
  );
}

/// The colours for [look].
ZadLookTokens zadLookTokens(ZadLook look) {
  return switch (look) {
    ZadLook.calm => _calm,
    ZadLook.luxe => _luxe,
    ZadLook.living => _living,
  };
}

const _calm = ZadLookTokens(
  bg: Color(0xFFF4F6F3),
  card: Color(0xFFFFFFFF),
  ink: Color(0xFF14201B),
  dim: Color(0xFF5B6963),
  line: Color(0xFFEBEEEA),
  accent: Color(0xFF0B7F60),
  onAccent: Color(0xFFFFFFFF),
  soft: Color(0xFFE3F4EC),
  budgetGradient: [Color(0xFFFFFFFF), Color(0xFFFFFFFF)],
  budgetInk: Color(0xFF14201B),
  budgetBar: Color(0xFF0F9B76),
  budgetButton: Color(0xFF0B7F60),
  budgetButtonInk: Color(0xFFFFFFFF),
);

const _luxe = ZadLookTokens(
  bg: Color(0xFF071D17),
  card: Color(0xFF102D25),
  ink: Color(0xFFF4F1E6),
  dim: Color(0xFFA9BDB3),
  line: Color(0xFF1E4137),
  accent: Color(0xFFE7D3A1),
  onAccent: Color(0xFF1D1A10),
  soft: Color(0xFF1B3F34),
  budgetGradient: [Color(0xFFF3E6C3), Color(0xFFD3B77A), Color(0xFFEBDCB2)],
  budgetInk: Color(0xFF221C0C),
  budgetBar: Color(0xFF0A382C),
  budgetButton: Color(0xFF0A382C),
  budgetButtonInk: Color(0xFFF3E6C3),
);

const _living = ZadLookTokens(
  bg: Color(0xFFFFF8EC),
  card: Color(0xFFFFFFFF),
  ink: Color(0xFF23201A),
  dim: Color(0xFF6C6557),
  line: Color(0xFFF1E9DA),
  accent: Color(0xFFC64F1E),
  onAccent: Color(0xFFFFFFFF),
  soft: Color(0xFFFFEBDD),
  budgetGradient: [Color(0xFFE0682F), Color(0xFFA93C10)],
  budgetInk: Color(0xFFFFFFFF),
  budgetBar: Color(0xFFFFE08A),
  budgetButton: Color(0xFFFFE08A),
  budgetButtonInk: Color(0xFF3B1A06),
);
