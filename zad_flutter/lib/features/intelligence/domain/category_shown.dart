/// A stored category as a screen shows it: only the «no category» bucket has
/// words of its own; the rest are the customer's stored data.
library;

import 'package:zad/core/l10n/l10n.dart';

/// [category], or the localized «other» for the uncategorised bucket.
String categoryShown(String category, ZadL10n l) =>
    category == 'أخرى' ? l.oblKindOther : category; // l10n: data
