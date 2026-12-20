/// The four-tab layout's tabs and their names (plan 5.2a, owner-approved
/// 2026-12-13).
library;

import 'package:zad/app/shell/zad_bottom_nav_bar.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/worlds/zad_world.dart';

/// The tabs, left to right in the bar (first on the reading side).
const List<ZadNavDestination> fourTabOrder = <ZadNavDestination>[
  ZadNavDestination.home,
  ZadNavDestination.family,
  ZadNavDestination.inventory,
  ZadNavDestination.money,
];

/// Opened from the avatar's account sheet.
const List<ZadWorld> fourTabAccountWorlds = <ZadWorld>[
  ZadWorld.profile,
  ZadWorld.prem,
];

/// The tab's name in the bar and the header.
String fourTabLabel(ZadNavDestination tab, ZadL10n l) => switch (tab) {
  ZadNavDestination.home => l.navFourToday,
  ZadNavDestination.family => l.navFourFamily,
  ZadNavDestination.inventory => l.navFourHome,
  ZadNavDestination.money => l.navFourMoney,
};
