/// The two Kotlin shell colours the header, the drawer and the camera sheet
/// share (`ui/components/ZadShell.kt`).
library;

import 'package:flutter/painting.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';

/// Kotlin's `primary`.
Color get kShellPrimary => ZadColors.forestEmerald;

/// Kotlin's `textPrimary` (`onSurface`, ZadNeutralDark).
Color get kShellTextPrimary => ZadColors.ink;
