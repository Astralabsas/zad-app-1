/// The attempts balance in the app's language.
library;

import 'package:zad/core/l10n/l10n.dart';

/// «محاولة واحدة», «3 محاولات», "3 tries": the noun agrees with the count.
String attemptsLabel(ZadL10n l, int n) => l.attCount(n < 0 ? 0 : n);

/// The plan's name as the account page says it.
String planName(ZadL10n l, String tier) => switch (tier) {
  'starter' => l.profilePlanBasic,
  'plus' => l.profilePlanPlus,
  'pro' => l.profilePlanUltra,
  _ => l.profilePlanFree,
};
