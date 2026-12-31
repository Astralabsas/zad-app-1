/// A stored category as a screen shows it: only the «no category» bucket has
/// words of its own; the rest are the customer's stored data.
library;

import 'package:zad/core/l10n/l10n.dart';

/// The bucket of rows with no category or name, as it is stored.
const String kNoCategory = 'أخرى'; // l10n: data

/// [category], or the localized «other» for the uncategorised bucket.
String categoryShown(String category, ZadL10n l) =>
    category == kNoCategory ? l.oblKindOther : category;
