/// The app shell.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/app/auth_gate.dart';
import 'package:zad/app/shell/zad_pet_dock.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/zad_look.dart';
import 'package:zad/core/design/zad_look_setting.dart';
import 'package:zad/core/design/zad_theme.dart';
import 'package:zad/core/l10n/app_language.dart';
import 'package:zad/core/l10n/device_strings.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/core/update/app_updater.dart';
import 'package:zad/features/auth/presentation/password_recovery_listener.dart';
import 'package:zad/features/places/application/street_alerts_controller.dart';
import 'package:zad/shared/ads/application/ads_policy.dart';
import 'package:zad/shared/ads/application/app_open.dart';
import 'package:zad/shared/ads/application/interstitials.dart';
import 'package:zad/shared/ads/data/ads_sdk.dart';
import 'package:zad/shared/companion/application/pet_stage_provider.dart';
import 'package:zad/shared/navigation/root_navigator.dart';
import 'package:zad/shared/seasons/season_accent_controller.dart';
import 'package:zad/shared/seasons/season_wash.dart';

/// Whether the app follows the phone's dark mode.
///
/// Off for the launch (2026-09-28). The tokens in `ZadColors` switch cleanly,
/// but 37 screens still paint 192 fixed `Color(0x…)` values and 173 plain
/// `Colors.white`/`Colors.black`, so a phone in dark mode got screens half
/// dark and half light, with unreadable text — the owner's «مشاكل في
/// الألوان». Turn this back on once those screens read their colours from the
/// tokens.
const bool followSystemDarkMode = false;

/// The root widget.
///
/// Opens on the gate, which is either the shell or the login screen — decided
/// on the first frame, from the session already restored off disk. There is
/// no Dart splash in front of it: the native one (flutter_native_splash.yaml)
/// carries the design until that first frame, so the phone shows one splash,
/// not a native one followed by a second, animated copy.
///
/// Light only for now: see [followSystemDarkMode].
class ZadApp extends ConsumerStatefulWidget {
  /// Creates the root widget.
  const new({super.key});

  @override
  ConsumerState<ZadApp> createState() => _ZadAppState();
}

class _ZadAppState extends ConsumerState<ZadApp> with WidgetsBindingObserver {
  // Opening a full screen warms the interstitial for the next real break.
  late final InterstitialRouteObserver _adBreaks = InterstitialRouteObserver(
    () => ref.read(interstitialsProvider),
  );
  // What the floating pet opens goes through the app's own navigator.
  late final GlobalKey<NavigatorState> _navigator = ref.read(
    rootNavigatorProvider,
  );
  DateTime? _pausedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // After the first frame and before any sign-in: a locked-out user is
    // signed out, and is the one who needs the new version.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => unawaited(ref.read(appUpdaterProvider).check()),
    );
    _applyLook(ref.read(zadLookProvider));
    ref.listenManual<ZadLook>(zadLookProvider, (_, look) {
      _applyLook(look);
      _repaint();
    });
    // Notifications built while the app is closed read the language here.
    ref.listenManual<Locale>(appLocaleProvider, (_, locale) {
      try {
        unawaited(
          saveDeviceLocale(ref.read(localStoreProvider).device, locale),
        );
      } on Object {
        // No store (a test).
      }
    }, fireImmediately: true);
    // A return after half an hour away may carry an App Open ad.
    ref.read(appOpenProvider);
    // Consent once a run, as soon as ads may show (Google's advice: at
    // launch). Until 2026-11-14 the form was asked for only from a tap on
    // «شاهد إعلان», so where the law asks for consent no banner, native
    // card, interstitial or App Open ad ever loaded before that tap —
    // measured on the emulator: «[ads] consent does not allow ads yet».
    // Outside those regions UMP shows nothing and this only warms the SDK.
    ref.listenManual<bool>(adsAllowedProvider, (was, allowed) {
      if (allowed && was != true) unawaited(AdsSdk.prepare());
    }, fireImmediately: true);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _pausedAt = ref.read(nowProvider)();
    } else if (state == AppLifecycleState.resumed) {
      final pausedAt = _pausedAt;
      _pausedAt = null;
      if (pausedAt != null) {
        unawaited(
          ref
              .read(appUpdaterProvider)
              .onResume(away: ref.read(nowProvider)().difference(pausedAt)),
        );
      }
    }
  }

  bool get _systemIsDark =>
      followSystemDarkMode &&
      WidgetsBinding.instance.platformDispatcher.platformBrightness ==
          Brightness.dark;

  @override
  void didChangePlatformBrightness() {
    final dark = _systemIsDark;
    if (dark == (ZadColors.look == null)) return;
    _applyLook(ref.read(zadLookProvider));
    _repaint();
  }

  /// A phone in dark mode (when followed) keeps the base dark palette.
  void _applyLook(ZadLook look) {
    ZadColors.look = _systemIsDark ? null : zadLookTokens(look);
    ZadColors.isDark = _systemIsDark || zadLookTokens(look).isDark;
  }

  void _repaint() {
    // The theme-aware [ZadColors] tokens are plain getters, so a widget that
    // reads one without also reading `Theme.of` would keep the old colour.
    // Every element is marked dirty instead — a rebuild, not a remount, so
    // routes, scroll positions and form state all survive the switch.
    void rebuild(Element element) {
      element
        ..markNeedsBuild()
        ..visitChildren(rebuild);
    }

    (context as Element).visitChildren(rebuild);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    // Watched, not read, and watched here rather than deeper in the tree: this
    // is what keeps the outbox runner alive for as long as the app is. Nothing
    // is rendered from it.
    ref
      ..watch(outboxRunnerProvider)
      // Street alerts' events while the app is open; nothing without a
      // geofence plugin or an account.
      ..watch(placesRunnerProvider);

    final accent = ref.watch(seasonAccentProvider);
    // Week 0 is the base look: no override at all.
    final seasonal = accent == null || accent.isBase ? null : accent;
    return MaterialApp(
      onGenerateTitle: (context) => context.l10n.appTitle,
      debugShowCheckedModeBanner: false,
      navigatorKey: _navigator,
      navigatorObservers: <NavigatorObserver>[
        _adBreaks,
        ref.watch(petStageProvider).observer,
      ],
      theme: ZadTheme.look(
        zadLookTokens(ref.watch(zadLookProvider)),
        accent: seasonal?.accent,
      ),
      darkTheme: ZadTheme.dark(accent: seasonal?.accent, tint: seasonal?.tint),
      themeMode: followSystemDarkMode ? ThemeMode.system : ThemeMode.light,
      // A switch is a swap, as in Compose: tweening from the light theme would
      // show the static tokens (already switched) against a half-dark scheme.
      themeAnimationDuration: Duration.zero,
      // The direction follows the locale: Arabic draws right to left, English
      // left to right (ZAD_PLAN ٦.١).
      locale: ref.watch(appLocaleProvider),
      supportedLocales: kZadLocales,
      localizationsDelegates: const <LocalizationsDelegate<Object>>[
        ZadL10n.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      // Status-bar icons for the screens with no AppBar to set them (the
      // onboarding screens, emulator 2026-11-01); an AppBar's own style, from
      // the theme, still wins under it.
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: ZadTheme.overlayStyleFor(Theme.of(context).brightness),
        child: SeasonWash(
          // رفيق زاد floats over every screen (zad_pet_dock.dart).
          child: ZadPetDock(
            navigatorKey: _navigator,
            child: child ?? const SizedBox.shrink(),
          ),
        ),
      ),
      // The reset link's new-password dialog sits over whichever screen the
      // gate shows (ZAD_PLAN ٠.١٠).
      home: const PasswordRecoveryListener(child: ZadAuthGate()),
    );
  }
}
