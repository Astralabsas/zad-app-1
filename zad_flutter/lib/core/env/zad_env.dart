/// Compile-time configuration.
///
/// Everything here is a `const` read from `--dart-define`, normally supplied in
/// bulk with `--dart-define-from-file=env.json`. Nothing is read from a file at
/// runtime, and `env.json` is gitignored, so no value reaches the repo:
///
/// ```sh
/// flutter run --dart-define-from-file=env.json
/// ```
///
/// ```json
/// { "SUPABASE_URL": "https://…supabase.co", "SUPABASE_ANON_KEY": "eyJ…" }
/// ```
///
/// The anon key is meant to be shipped in the app — RLS, not secrecy, is what
/// protects the data. It is kept out of the repo because rotating a key that is
/// committed means rewriting history, not because possessing it grants
/// anything.
library;

/// The build's configuration.
abstract final class ZadEnv {
  /// Lets the customer interrupt زاد by speaking over it (voice sheet).
  /// Off until the echo thresholds are tuned on a phone.
  static const bool bargeIn = bool.fromEnvironment('ZAD_BARGE_IN');

  /// The Supabase project URL.
  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');

  /// The Supabase anon key.
  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
  );

  /// The Amazon Associates store id every amazon.sa link carries. Public by
  /// nature (it is in every link); `.env.example`'s value is the default so a
  /// build without it still earns the commission.
  static const String amazonAssociateTag = String.fromEnvironment(
    'AMAZON_ASSOCIATE_TAG',
    defaultValue: 'zad0b-21',
  );

  /// The store id for amazon.eg. Associates is a separate programme per
  /// store: the Saudi id earns nothing on amazon.eg, so Egypt has its own
  /// (owner, 2026-10-10).
  static const String amazonAssociateTagEg = String.fromEnvironment(
    'AMAZON_ASSOCIATE_TAG_EG',
    defaultValue: 'zad04-21',
  );

  /// The store ids for amazon.ae, amazon.com.tr and amazon.com. Empty until
  /// the owner joins that programme: such a link then becomes a tagged search
  /// in the account's own store (`commissionUrl`).
  static const String amazonAssociateTagAe = String.fromEnvironment(
    'AMAZON_ASSOCIATE_TAG_AE',
  );

  /// See [amazonAssociateTagAe].
  static const String amazonAssociateTagTr = String.fromEnvironment(
    'AMAZON_ASSOCIATE_TAG_TR',
  );

  /// See [amazonAssociateTagAe].
  static const String amazonAssociateTagUs = String.fromEnvironment(
    'AMAZON_ASSOCIATE_TAG_US',
  );

  /// Where crash reports go (Sentry, org `zad-9u`, project `flutter`). A DSN
  /// is public by design — it ships inside every APK and only lets a client
  /// *send* events — so it defaults here, like the associate tag, and every
  /// build reports without an env.json entry. `SENTRY_DSN=""` turns it off.
  static const String sentryDsn = String.fromEnvironment(
    'SENTRY_DSN',
    defaultValue:
        'https://763634d3af16091f9a83cb8a1e854af2@o4512172184043520'
        '.ingest.us.sentry.io/4512172230443008',
  );

  // The four AdMob units fall back to the production ids (public by nature:
  // they ship in the APK). An unset CI secret arrives as an empty define, so
  // the fallback is taken on empty, not only on absent; a non-empty define
  // overrides. Debug builds use Google's test units regardless.
  static const String _interstitialSet = String.fromEnvironment(
    'ADMOB_INTERSTITIAL_UNIT',
  );
  static const String _inlineSet = String.fromEnvironment('ADMOB_INLINE_UNIT');
  static const String _nativeSet = String.fromEnvironment('ADMOB_NATIVE_UNIT');
  static const String _appOpenSet = String.fromEnvironment(
    'ADMOB_APP_OPEN_UNIT',
  );
  static const String _admobPub = 'ca-app-pub-4433736715872551';

  /// The AdMob interstitial unit (the full-screen ad at natural breaks,
  /// `InterstitialPacer`).
  static String get admobInterstitialUnit =>
      _interstitialSet.isEmpty ? '$_admobPub/4975501130' : _interstitialSet;

  /// The AdMob banner unit drawn inline, in its own room under a reply of
  /// Zad and on the receipt-reading screen (`ZadInlineAd`, owner 11/11: one
  /// ad per AI request).
  static String get admobInlineUnit =>
      _inlineSet.isEmpty ? '$_admobPub/2344955019' : _inlineSet;

  /// The AdMob native-advanced unit: a card in the app's own look inside the
  /// deals and recipes lists (`ZadNativeAd`).
  static String get admobNativeUnit =>
      _nativeSet.isEmpty ? '$_admobPub/3901579260' : _nativeSet;

  /// The AdMob App Open unit: one full-screen ad when the customer comes
  /// back after half an hour away, four a day at most (`AppOpen`).
  static String get admobAppOpenUnit =>
      _appOpenSet.isEmpty ? '$_admobPub/8221804513' : _appOpenSet;

  /// Children's school zones (docs/agent/ZAD_LIVING_BRAIN.md slice 2). Off by
  /// default since 2026-11-20: Play rejected version code 11 for declaring the
  /// isMonitoringTool flag, which is reserved for monitoring apps, so the
  /// manifest no longer declares it, and a build that watched children's
  /// locations without that declaration would break the same policy. With it
  /// off the app offers no zones and watches none.
  /// `--dart-define=ENABLE_KIDS_GEOFENCING=true` turns it back on for a
  /// sideloaded build only.
  static const bool kidsGeofencing = bool.fromEnvironment(
    'ENABLE_KIDS_GEOFENCING',
  );

  /// Whether both values were supplied at build time.
  static bool get isConfigured =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

  /// Throws unless the build was configured.
  ///
  /// This fails at startup on purpose. An unconfigured build that starts anyway
  /// looks like a working offline app until the first sync silently never
  /// happens.
  static void requireConfigured() {
    if (isConfigured) return;
    throw StateError(
      'SUPABASE_URL and SUPABASE_ANON_KEY were not set at build time. '
      'Pass --dart-define-from-file=env.json (see lib/core/env/zad_env.dart).',
    );
  }
}
