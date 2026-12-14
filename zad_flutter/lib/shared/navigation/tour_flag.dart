/// Kill switch for the guided tour (plan 5.6): the first-run tour and the
/// «جولة» button on Home. Build with
/// `--dart-define=ZAD_TOUR=false` to hide both.
library;

/// Whether the tour is on.
const bool kTourEnabled = bool.fromEnvironment('ZAD_TOUR', defaultValue: true);
