import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/core/design/zad_theme.dart';

void main() {
  // The clock and battery were near-invisible on the light onboarding screens
  // (emulator, 2026-11-01): a transparent AppBar left the icon colour to a
  // guess, and nothing set it for screens with no AppBar at all. And with no
  // bar colour, Android before 15 drew a grey band (emulator, 2026-12-23).
  for (final (name, theme, brightness, icons) in [
    ('light', ZadTheme.light(), Brightness.light, Brightness.dark),
    ('dark', ZadTheme.dark(), Brightness.dark, Brightness.light),
  ]) {
    test('the $name theme draws $icons icons on a clear status bar', () {
      for (final style in <SystemUiOverlayStyle?>[
        theme.appBarTheme.systemOverlayStyle,
        ZadTheme.overlayStyleFor(brightness),
      ]) {
        expect(style!.statusBarIconBrightness, icons);
        expect(style.statusBarColor, Colors.transparent);
      }
    });
  }
}
