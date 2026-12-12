// The screens the emulator's backend check opens (integration_test/
// backend_check_test.dart) against the real server with a QA account.
//
// READ ONLY, by construction: every entry is a page that only shows data. The
// first walk never taps a button on it; the button walk that follows
// (button_walk.dart) presses only what button_deny.dart lets through. No
// add/edit sheet, no scan, no voice, no paywall, no sign-out. test/architecture/backend_routes_test.dart keeps this
// list honest: a name that looks like a write fails the build.

/// What kind of entry it is.
enum BackendRouteKind {
  /// A tab of the bottom bar.
  tab,

  /// A page opened through ZadScreens.
  screen,
}

/// One read-only screen of the walk.
class BackendRoute {
  /// Creates the entry.
  const new(this.name, this.kind);

  /// ASCII name: the screenshot file name and the summary line.
  final String name;

  /// How it is reached.
  final BackendRouteKind kind;
}

/// The walk, in order. Home, inventory, money, glucose, pharmacy, chef,
/// memory, settings and the store, plus the other tabs and a few pages.
const List<BackendRoute> backendRoutes = <BackendRoute>[
  BackendRoute('home', BackendRouteKind.tab),
  BackendRoute('money', BackendRouteKind.tab),
  BackendRoute('inventory', BackendRouteKind.tab),
  BackendRoute('family', BackendRouteKind.tab),
  BackendRoute('pantry', BackendRouteKind.screen),
  BackendRoute('pharmacy', BackendRouteKind.screen),
  BackendRoute('chef', BackendRouteKind.screen),
  BackendRoute('glucose', BackendRouteKind.screen),
  BackendRoute('memory', BackendRouteKind.screen),
  BackendRoute('settings', BackendRouteKind.screen),
  BackendRoute('store_nearby', BackendRouteKind.screen),
  BackendRoute('store_offers', BackendRouteKind.screen),
  BackendRoute('store_prices', BackendRouteKind.screen),
  BackendRoute('notifications', BackendRouteKind.screen),
  BackendRoute('profile', BackendRouteKind.screen),
  BackendRoute('brain_hub', BackendRouteKind.screen),
];

/// Words that mean a screen can write, buy or leave. None may appear in a
/// route name.
const List<String> backendForbiddenWords = <String>[
  'add',
  'save',
  'delete',
  'remove',
  'buy',
  'pay',
  'paywall',
  'sheet',
  'scan',
  'camera',
  'voice',
  'edit',
  'quick',
  'commit',
  'sign_out',
  'signout',
];
