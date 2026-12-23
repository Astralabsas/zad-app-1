/// A stored expense category in the customer's language.
library;

import 'package:zad/core/l10n/l10n.dart';

/// The name [category] is shown under; the stored value stays Arabic. A name
/// the customer or the bank wrote is shown as it is.
String categoryLabel(ZadL10n l, String category) => switch (category) {
  // l10n: data-begin
  'البقالة' => l.txCatGrocery,
  'المطاعم' => l.txCatRestaurants,
  'المواصلات' => l.txCatTransport,
  'الوقود' => l.txCatFuel,
  'الفواتير' => l.txCatBills,
  'الاشتراكات' => l.txCatSubscriptions,
  'الرعاية الصحية' => l.txCatHealth,
  'التعليم' => l.txCatEducation,
  'الترفيه' => l.txCatFun,
  'الملابس' => l.txCatClothes,
  'الأقساط' => l.txCatInstallments,
  'أخرى' => l.txCatOther,
  'دخل' => l.txCatIncome,
  // l10n: data-end
  _ => category,
};
