/// A stored medicine unit in the customer's language.
library;

import 'package:zad/core/l10n/l10n.dart';

/// A stored unit in the customer's language; one the box printed that the
/// list lacks is shown as it is.
String medicineUnitLabel(ZadL10n l, String? unit) => switch (unit) {
  // l10n: data-begin
  'قرص' => l.phUnitTablet,
  'كبسولة' => l.phUnitCapsule,
  'مل' => l.phUnitMl,
  'بخاخ' => l.phUnitSpray,
  'نقطة' => l.phUnitDrop,
  'دهان' => l.phUnitCream,
  'كيس' => l.phUnitSachet,
  'أمبول' => l.phUnitAmpoule,
  'علبة' => l.phUnitBox,
  // l10n: data-end
  _ => unit ?? '',
};
