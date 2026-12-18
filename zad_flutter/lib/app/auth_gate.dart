/// Which of the two apps this is: the one behind a session, and the one in
/// front of it.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/app/link/app_link.dart';
import 'package:zad/app/zad_shell.dart';
import 'package:zad/core/design/components/zad_art_loading.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/auth/presentation/login_screen.dart';
import 'package:zad/features/market/presentation/market_selection_screen.dart';
import 'package:zad/features/onboarding/application/first_steps_controller.dart';
import 'package:zad/features/onboarding/application/intro_controller.dart';
import 'package:zad/features/onboarding/application/introduction_gate.dart';
import 'package:zad/features/onboarding/presentation/first_steps_screen.dart';
import 'package:zad/features/onboarding/presentation/intro_screen.dart';
import 'package:zad/features/onboarding/presentation/introduce_yourself_screen.dart';
import 'package:zad/features/onboarding/presentation/splash_moment.dart';
import 'package:zad/shared/auth/application/auth_controller.dart';
import 'package:zad/shared/auth/application/session_controller.dart';
import 'package:zad/shared/market/application/market_gate_controller.dart';
import 'package:zad/shared/staff/invite_value_card_screen.dart';
import 'package:zad/shared/worlds/art/zad_art.dart';
import 'package:zad/shared/worlds/art/zad_art_kinds.dart';

/// Holds an incoming `staff_invite` deep-link code captured before full
/// onboarding completes so [ZadAuthGate] can present [InviteValueCardScreen]
/// immediately.
class PendingStaffInviteController extends Notifier<String?> {
  @override
  String? build() => null;

  /// Captures [code] when non-empty.
  void setCode(String code) {
    final trimmed = code.trim();
    if (trimmed.isNotEmpty) state = trimmed;
  }

  /// Clears the active value-card overlay.
  void clear() => state = null;
}

/// Pending staff invite code captured before full onboarding.
final pendingStaffInviteProvider =
    NotifierProvider<PendingStaffInviteController, String?>(
      PendingStaffInviteController.new,
    );

/// Shows the shell to a signed-in customer whose account has a market, the
/// market picker to one whose account has none, «عرّفني بيك» to one whose
/// profile the server says is incomplete, and the login screen to everyone
/// else — after the introduction, on a phone that has not seen it.
///
/// When a `staff_invite` deep link arrives before full onboarding finishes,
/// [InviteValueCardScreen] opens immediately so the invitee sees value and can
/// respond to a pending trip before signing up.
class ZadAuthGate extends ConsumerStatefulWidget {
  /// Creates the gate.
  const new({super.key});

  @override
  ConsumerState<ZadAuthGate> createState() => _ZadAuthGateState();
}

class _ZadAuthGateState extends ConsumerState<ZadAuthGate> {
  AppLinkIntake? _links;
  bool _listening = false;
  bool _lastInShell = false;

  @override
  void initState() {
    super.initState();
    final signedIn = ref.read(sessionControllerProvider) != null;
    final gate = signedIn ? ref.read(marketGateProvider) : MarketGate.unknown;
    final inShell = _isInShellSync(signedIn: signedIn, gate: gate);
    _lastInShell = inShell;
    if (!inShell) _attachLinks();
  }

  @override
  void dispose() {
    if (_listening && !_lastInShell) _links?.close();
    super.dispose();
  }

  bool _isInShellSync({required bool signedIn, required MarketGate gate}) {
    if (!signedIn) return false;
    if (gate == MarketGate.checking || gate == MarketGate.missing) return false;
    if (ref.read(needsIntroductionProvider)) return false;
    if (ref.read(firstStepsDueProvider)) return false;
    return true;
  }

  void _attachLinks() {
    if (_listening) return;
    _listening = true;
    final intake = ref.read(appLinkIntakeProvider);
    _links = intake;
    unawaited(
      intake.listen((link) {
        if (!mounted) return;
        if (link.target == AppLinkTarget.staffInvite && link.code != null) {
          ref.read(pendingStaffInviteProvider.notifier).setCode(link.code!);
        }
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final signedIn = ref.watch(sessionControllerProvider) != null;
    final pendingInvite = ref.watch(pendingStaffInviteProvider);

    if (!signedIn) {
      _lastInShell = false;
      if (!_listening) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _attachLinks();
        });
      }
      if (pendingInvite != null) {
        return _buildInviteCard(pendingInvite, signedIn: false);
      }
      // A phone that has never seen Zad meets the launch moment once, then is
      // shown what Zad does before it is asked for an email address.
      if (!ref.watch(splashSeenProvider)) {
        return SplashMoment(
          onDone: ref.read(splashSeenProvider.notifier).markSeen,
        );
      }
      return ref.watch(introSeenProvider)
          ? const LoginScreen()
          : const IntroScreen();
    }

    // Zad learns who it is talking to before it asks where: the name comes
    // ahead of the country, and the market picker only follows once the
    // introduction is done.
    final gate = ref.watch(marketGateProvider);
    final needsIntro = ref.watch(needsIntroductionProvider);
    final firstStepsDue = ref.watch(firstStepsDueProvider);
    final inShell =
        gate != MarketGate.checking &&
        gate != MarketGate.missing &&
        !needsIntro &&
        !firstStepsDue;
    _lastInShell = inShell;
    if (inShell) {
      _listening = false;
      _links = null;
    } else {
      if (!_listening) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _attachLinks();
        });
      }
      if (pendingInvite != null && gate != MarketGate.checking) {
        return _buildInviteCard(pendingInvite, signedIn: true);
      }
    }

    return switch (gate) {
      MarketGate.checking => const _Checking(),
      MarketGate.missing || MarketGate.chosen || MarketGate.unknown =>
        needsIntro
            ? const IntroduceYourselfScreen()
            : gate == MarketGate.missing
            ? const MarketSelectionScreen()
            : firstStepsDue
            ? const FirstStepsScreen()
            : const ZadShell(),
    };
  }

  Widget _buildInviteCard(String code, {required bool signedIn}) =>
      InviteValueCardScreen(
        code: code,
        onContinueToSignup: () {
          unawaited(savePendingStaffInviteCode(ref, code));
          if (!signedIn) {
            ref.read(splashSeenProvider.notifier).markSeen();
            ref.read(introSeenProvider.notifier).markSeen();
            ref
                .read(authControllerProvider.notifier)
                .setMode(AuthMode.signUp);
          }
          ref.read(pendingStaffInviteProvider.notifier).clear();
        },
        onDismiss: () {
          unawaited(savePendingStaffInviteCode(ref, code));
          ref.read(pendingStaffInviteProvider.notifier).clear();
        },
      );
}

/// The one moment the gate waits on the server.
class _Checking extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) => Scaffold(
    body: DecoratedBox(
      decoration: BoxDecoration(gradient: ZadColors.canvas),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ZadArtLoading(art: ZadArt.icon(ZadIconArt.house, size: 64)),
            Text(
              context.l10n.authPreparingAccount,
              style: ZadType.bodyMedium.copyWith(color: ZadColors.inkMuted),
            ),
          ],
        ),
      ),
    ),
  );
}
