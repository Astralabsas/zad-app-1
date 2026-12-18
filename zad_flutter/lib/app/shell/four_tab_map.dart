/// Where each of the 25 worlds lives in the four-tab layout (plan 5.2a,
/// owner-approved 2026-12-13). Every world has exactly one place.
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

/// Worlds each tab owns. النهارده's are opened from the home screen it shows
/// (and the header's bell), so its hub is the home itself; the centre button
/// owns chat and brain; the avatar sheet owns profile and premium.
const Map<ZadNavDestination, List<ZadWorld>> fourTabWorlds =
    <ZadNavDestination, List<ZadWorld>>{
      ZadNavDestination.home: <ZadWorld>[
        ZadWorld.home,
        ZadWorld.notif,
      ],
      ZadNavDestination.family: <ZadWorld>[
        ZadWorld.family,
        ZadWorld.comp,
        ZadWorld.tas,
        ZadWorld.games,
        ZadWorld.ach,
        ZadWorld.appt,
      ],
      ZadNavDestination.inventory: <ZadWorld>[
        ZadWorld.inv,
        ZadWorld.shop,
        ZadWorld.ph,
        ZadWorld.chef,
        ZadWorld.maint,
        ZadWorld.docs,
        ZadWorld.prices,
        ZadWorld.places,
      ],
      ZadNavDestination.money: <ZadWorld>[
        ZadWorld.budget,
        ZadWorld.tx,
        ZadWorld.stmt,
        ZadWorld.subs,
        ZadWorld.offers,
      ],
    };

/// Opened by the raised centre button.
const List<ZadWorld> fourTabCentreWorlds = <ZadWorld>[
  ZadWorld.chat,
  ZadWorld.brain,
];

/// Opened from the avatar's account sheet.
const List<ZadWorld> fourTabAccountWorlds = <ZadWorld>[
  ZadWorld.profile,
  ZadWorld.prem,
];

/// Every world the layout places, in order, with repeats kept (a test counts).
List<ZadWorld> get fourTabAllWorlds => <ZadWorld>[
  for (final w in fourTabWorlds.values) ...w,
  ...fourTabCentreWorlds,
  ...fourTabAccountWorlds,
];

/// The tab's name in the bar and the header.
String fourTabLabel(ZadNavDestination tab, ZadL10n l) => switch (tab) {
  ZadNavDestination.home => l.navFourToday,
  ZadNavDestination.family => l.navFourFamily,
  ZadNavDestination.inventory => l.navFourHome,
  ZadNavDestination.money => l.navFourMoney,
};
