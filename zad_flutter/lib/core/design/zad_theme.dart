/// The `ThemeData` the tokens add up to — Kotlin's `AppTheme` (`Theme.kt`)
/// with `ZadColorScheme` / `ZadDarkColorScheme` (`ZadTheme.kt`).
///
/// Like Kotlin, the app follows the system setting (`isSystemInDarkTheme()`);
/// there is no in-app toggle.
///
/// The schemes set every slot Kotlin sets, with the same value. The slots
/// Kotlin leaves unset are filled with what Compose Material3 1.3.0 (the
/// version the Kotlin BOM `2024.09.00` resolves) fills them with — read from
/// the library's own `ColorLightTokens`/`ColorDarkTokens`, not remembered.
/// They matter: a Kotlin `AlertDialog` with no `containerColor` is drawn in
/// `surfaceContainerHigh` (#ECE6F0), a snackbar in `inverseSurface`, and
/// Flutter's Material 3 components read the same slots.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:zad/core/design/foundation/squircle.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_extended_colors.dart';
import 'package:zad/core/design/tokens/zad_palette.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/zad_look.dart';

/// No ripple, and the same light tick as `ZadPressable`, for every Material
/// button, row and chip at once.
class ZadTickSplash extends InteractiveInkFeatureFactory {
  /// Creates the factory.
  const new();

  @override
  InteractiveInkFeature create({
    required MaterialInkController controller,
    required RenderBox referenceBox,
    required Offset position,
    required Color color,
    required TextDirection textDirection,
    bool containedInkWell = false,
    RectCallback? rectCallback,
    BorderRadius? borderRadius,
    ShapeBorder? customBorder,
    double? radius,
    VoidCallback? onRemoved,
  }) {
    unawaited(HapticFeedback.selectionClick());
    return NoSplash.splashFactory.create(
      controller: controller,
      referenceBox: referenceBox,
      position: position,
      color: color,
      textDirection: textDirection,
      containedInkWell: containedInkWell,
      rectCallback: rectCallback,
      borderRadius: borderRadius,
      customBorder: customBorder,
      radius: radius,
      onRemoved: onRemoved,
    );
  }
}

/// Builds the app theme.
abstract final class ZadTheme {
  /// Kotlin's `ZadColorScheme`.
  static const ColorScheme lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: ZadPalette.forestEmerald,
    onPrimary: ZadPalette.onAccent,
    primaryContainer: ZadPalette.emeraldContainer,
    onPrimaryContainer: ZadPalette.forestEmerald,
    secondary: ZadPalette.mustardOchre,
    onSecondary: ZadPalette.onAccent,
    secondaryContainer: ZadPalette.mustardContainer,
    onSecondaryContainer: ZadPalette.mustardInk,
    tertiary: ZadPalette.terracottaRust,
    onTertiary: ZadPalette.onAccent,
    tertiaryContainer: ZadPalette.terracottaContainer,
    onTertiaryContainer: ZadPalette.terracottaDark,
    surface: ZadPalette.iosSurface,
    onSurface: ZadPalette.neutralDark,
    // Kotlin's `surfaceVariant`. Flutter renamed the slot.
    surfaceContainerHighest: ZadPalette.iosSurfaceVariant,
    onSurfaceVariant: ZadPalette.neutralMuted,
    outline: ZadPalette.iosOutline,
    outlineVariant: ZadPalette.outlineVariant,
    error: ZadPalette.terracottaRust,
    onError: ZadPalette.onAccent,
    errorContainer: ZadPalette.terracottaContainer,
    onErrorContainer: ZadPalette.terracottaDark,
    // Unset in Kotlin — Compose M3 1.3.0 baseline.
    surfaceTint: ZadPalette.forestEmerald,
    inversePrimary: Color(0xFFD0BCFF),
    inverseSurface: Color(0xFF322F35),
    onInverseSurface: Color(0xFFF5EFF7),
    scrim: Color(0xFF000000),
    shadow: Color(0xFF000000),
    surfaceBright: Color(0xFFFEF7FF),
    surfaceDim: Color(0xFFDED8E1),
    surfaceContainerLowest: Color(0xFFFFFFFF),
    surfaceContainerLow: Color(0xFFF7F2FA),
    surfaceContainer: Color(0xFFF3EDF7),
    surfaceContainerHigh: Color(0xFFECE6F0),
  );

  /// Kotlin's `ZadDarkColorScheme`.
  static const ColorScheme darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: ZadPalette.emeraldOnDark,
    onPrimary: ZadPalette.onAccentDark,
    primaryContainer: ZadPalette.emeraldContainerOnDark,
    onPrimaryContainer: ZadPalette.emeraldOnDark,
    secondary: ZadPalette.mustardOnDark,
    onSecondary: ZadPalette.onAccentDark,
    secondaryContainer: ZadPalette.mustardContainerOnDark,
    onSecondaryContainer: ZadPalette.mustardOnDark,
    tertiary: ZadPalette.terracottaOnDark,
    onTertiary: ZadPalette.onAccentDark,
    tertiaryContainer: ZadPalette.terracottaContainerOnDark,
    onTertiaryContainer: ZadPalette.terracottaOnDark,
    surface: ZadPalette.iosSurfaceDark,
    onSurface: ZadPalette.neutralOnDark,
    surfaceContainerHighest: ZadPalette.iosSurfaceVariantDark,
    onSurfaceVariant: ZadPalette.neutralMutedOnDark,
    outline: ZadPalette.iosOutlineDark,
    outlineVariant: ZadPalette.iosOutlineDark,
    error: ZadPalette.terracottaOnDark,
    onError: ZadPalette.onAccentDark,
    errorContainer: ZadPalette.terracottaContainerOnDark,
    onErrorContainer: ZadPalette.terracottaOnDark,
    // Unset in Kotlin — Compose M3 1.3.0 baseline.
    surfaceTint: ZadPalette.emeraldOnDark,
    inversePrimary: Color(0xFF6750A4),
    inverseSurface: Color(0xFFE6E0E9),
    onInverseSurface: Color(0xFF322F35),
    scrim: Color(0xFF000000),
    shadow: Color(0xFF000000),
    surfaceBright: Color(0xFF3B383E),
    surfaceDim: Color(0xFF141218),
    surfaceContainerLowest: Color(0xFF0F0D13),
    surfaceContainerLow: Color(0xFF1D1B20),
    surfaceContainer: Color(0xFF211F26),
    surfaceContainerHigh: Color(0xFF2B2930),
  );

  /// Kotlin's `colorScheme.background`, which Flutter's scheme no longer
  /// carries. The scaffold is painted with it.
  static Color backgroundOf(Brightness brightness) =>
      brightness == Brightness.dark
      ? ZadPalette.iosBackgroundDark
      : ZadPalette.iosBackground;

  /// Status-bar icons that read on [brightness]'s background: dark icons on
  /// the light theme, light ones on the dark. Screens without an AppBar get
  /// the same from the app root.
  static SystemUiOverlayStyle overlayStyleFor(Brightness brightness) =>
      (brightness == Brightness.dark
              ? SystemUiOverlayStyle.light
              : SystemUiOverlayStyle.dark)
          // Below Android 15 an unset colour is a grey band over the header.
          .copyWith(statusBarColor: Colors.transparent);

  /// The light theme. [accent] and [tint] (the seasonal accent) replace the
  /// primary colour and give the page a hint of colour; null is the base look.
  static ThemeData light({Color? accent, Color? tint}) => _build(
    accent == null
        ? lightScheme
        : lightScheme.copyWith(
            primary: accent,
            onPrimaryContainer: accent,
            surfaceTint: accent,
          ),
    ZadExtendedColors.light,
    _tinted(ZadPalette.iosBackground, tint),
  );

  /// The dark theme; the accent is lightened to read on dark surfaces.
  static ThemeData dark({Color? accent, Color? tint}) {
    final onDark = accent == null
        ? null
        : Color.lerp(accent, const Color(0xFFFFFFFF), 0.5)!;
    return _build(
      onDark == null
          ? darkScheme
          : darkScheme.copyWith(
              primary: onDark,
              onPrimaryContainer: onDark,
              surfaceTint: onDark,
            ),
      ZadExtendedColors.dark,
      _tinted(ZadPalette.iosBackgroundDark, tint),
    );
  }

  /// The theme of one look: its background, card, ink and accent over the
  /// light or dark scheme. [accent] is the seasonal accent, when there is one.
  static ThemeData look(ZadLookTokens t, {Color? accent}) {
    final primary = accent == null
        ? t.accent
        : t.isDark
        ? Color.lerp(accent, const Color(0xFFFFFFFF), 0.5)!
        : accent;
    return _build(
      (t.isDark ? darkScheme : lightScheme).copyWith(
        primary: primary,
        onPrimary: t.onAccent,
        primaryContainer: t.soft,
        onPrimaryContainer: primary,
        secondaryContainer: t.soft,
        onSecondaryContainer: t.ink,
        surfaceTint: primary,
        surface: t.card,
        onSurface: t.ink,
        onSurfaceVariant: t.dim,
        outlineVariant: t.line,
        surfaceContainerLowest: t.card,
        surfaceContainerLow: t.card,
        surfaceContainer: t.card,
        surfaceContainerHigh: t.card,
        surfaceContainerHighest: t.soft,
      ),
      t.isDark ? ZadExtendedColors.dark : ZadExtendedColors.light,
      t.bg,
    );
  }

  static Color _tinted(Color base, Color? tint) =>
      tint == null ? base : Color.lerp(base, tint, 0.03)!;

  static ThemeData _build(
    ColorScheme scheme,
    ZadExtendedColors ext,
    Color background,
  ) {
    return ThemeData(
      useMaterial3: true,
      brightness: scheme.brightness,
      colorScheme: scheme,
      extensions: <ThemeExtension<dynamic>>[ext],
      scaffoldBackgroundColor: background,
      canvasColor: background,
      textTheme: ZadType.textTheme.apply(
        bodyColor: scheme.onSurface,
        displayColor: scheme.onSurface,
      ),
      fontFamily: kZadArabicFont,

      // Material's ripple is the wrong feedback for this language. Presses are
      // answered with a scale and a haptic (see ZadPressable), which is what
      // iOS does and what a squircle card can express without a spreading
      // circle fighting its corners. Ordinary buttons get the same tick here.
      splashFactory: const ZadTickSplash(),
      highlightColor: Colors.transparent,

      cardTheme: CardThemeData(
        color: scheme.surface,
        elevation: 0,
        shape: zadSquircle(ZadRadii.card),
        margin: EdgeInsets.zero,
      ),
      // One back arrow: the chevron the world headers draw, not the stock
      // arrow a plain AppBar adds (5.8). Both mirror in Arabic.
      actionIconTheme: ActionIconThemeData(
        backButtonIconBuilder: (_) =>
            const Icon(Icons.arrow_back_ios_new_rounded),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        // A transparent bar leaves Flutter to guess the status-bar icons, and
        // over the light background it guessed white: the clock and battery
        // were near-invisible on «عرّفني بيك», «أول خطوة» and the budget
        // screen (emulator, 2026-11-01). The icons follow the theme instead.
        systemOverlayStyle: overlayStyleFor(scheme.brightness),
      ),
      dividerTheme: const DividerThemeData(
        color: ZadColors.hairline,
        thickness: 0.5,
        space: 0.5,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(kZadMinTapTarget + 8),
          shape: zadSquircle(ZadRadii.chip),
          textStyle: ZadType.labelLarge,
        ),
      ),
      // Kotlin's sheets pass `containerColor = surface` (13 of 14).
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: zadSquircle(ZadRadii.sheet),
        showDragHandle: true,
      ),
      // Compose Material3 1.3.0's progress indicators: a gap between the
      // indicator and its track, and a stop dot at the track's end.
      // ignore: deprecated_member_use
      progressIndicatorTheme: const ProgressIndicatorThemeData(year2023: false),
      // Compose's snackbar default: inverseSurface / inverseOnSurface.
      snackBarTheme: SnackBarThemeData(
        contentTextStyle: ZadType.bodyMedium.copyWith(
          color: scheme.onInverseSurface,
        ),
        shape: zadSquircle(ZadRadii.chip),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
