/// The word a necessity level is shown as.
library;

import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/inventory/domain/necessity.dart';

/// [level] in the app's language.
String necessityText(ZadL10n l, Necessity level) => switch (level) {
  Necessity.essential => l.necessityEssential,
  Necessity.important => l.necessityImportant,
  Necessity.luxury => l.necessityLuxury,
};
