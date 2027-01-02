/// رفيق زاد over the whole app: a floating pet above the bottom bar that
/// stays on every screen (owner, 2026-12-04: «رجع زادو فوق البار»), dragged
/// to either side. It stands above the Navigator, so a pushed page does not
/// cover it, and steps out for sheets, dialogs, the drawer, the keyboard, the
/// camera, the chat and the games (`pet_stage.dart`).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/features/bank/presentation/bank_access_guide_screen.dart';
import 'package:zad/features/chat/presentation/agent_screen_router.dart';
import 'package:zad/features/voice/presentation/zad_voice_sheet.dart';
import 'package:zad/shared/chat/domain/agent_screen.dart';
import 'package:zad/shared/companion/application/pet_stage_provider.dart';
import 'package:zad/shared/companion/presentation/companion_moments.dart';
import 'package:zad/shared/companion/presentation/companion_pet.dart';
import 'package:zad/shared/companion/presentation/pet_stage.dart';

/// Wraps the app's Navigator (`MaterialApp.builder`).
class ZadPetDock extends ConsumerStatefulWidget {
  /// Creates it over [child].
  const new({required this.navigatorKey, required this.child, super.key});

  /// The app's navigator: what the pet opens goes through it.
  final GlobalKey<NavigatorState> navigatorKey;

  /// The Navigator.
  final Widget child;

  /// Under the header's buttons: the pet never goes above this.
  static const double headerClear = 84;

  /// The bottom bar (80dp) and the page's buttons docked over it (68dp), so a
  /// moved Zado stands on neither (owner, 2026-12-05). At rest he is below
  /// this, in the lane the bar leaves beside its pill.
  static const double barClear = 152;

  @override
  ConsumerState<ZadPetDock> createState() => _ZadPetDockState();
}

class _ZadPetDockState extends ConsumerState<ZadPetDock> {
  // Its own Overlay: above the Navigator there is none, and the pet's bubble
  // needs one.
  late final OverlayEntry _entry = OverlayEntry(builder: _pet);

  BuildContext _host() =>
      widget.navigatorKey.currentState?.overlay?.context ?? context;

  @override
  void dispose() {
    _entry
      ..remove()
      ..dispose();
    super.dispose();
  }

  bool _onScroll(PetStage stage, ScrollNotification n) {
    final m = n.metrics;
    if (m.axis != Axis.vertical) return false;
    if (n is UserScrollNotification) {
      if (n.direction == ScrollDirection.reverse) stage.reading.value = true;
      if (n.direction == ScrollDirection.forward) stage.reading.value = false;
    }
    if (n is ScrollEndNotification &&
        (m.extentBefore < 1 || m.extentAfter < 1)) {
      stage.reading.value = false;
    }
    return false;
  }

  Widget _pet(BuildContext context) => Consumer(
    builder: (context, ref, _) {
      final stage = ref.watch(petStageProvider);
      return ListenableBuilder(
        listenable: stage,
        builder: (context, _) {
          if (!stage.mounted) return const SizedBox.shrink();
          final media = MediaQuery.of(context);
          // The keyboard takes the bottom of the page.
          final seen = stage.clear && media.viewInsets.bottom == 0;
          return Stack(
            children: <Widget>[
              Positioned.fill(
                top: media.padding.top + ZadPetDock.headerClear,
                bottom: media.padding.bottom,
                // Kept while hidden: its place and its moments stay.
                child: Offstage(
                  offstage: !seen,
                  child: TickerMode(
                    enabled: seen,
                    child: CompanionMoments(
                      host: _host,
                      child: CompanionFloatingPet(
                        host: _host,
                        visible: seen,
                        reading: stage.reading,
                        bottomClear: ZadPetDock.barClear,
                        onShell: stage.onShell,
                        onRoom: stage.setRoom,
                        onGo: (screen) => openAgentScreen(
                          _host(),
                          ref,
                          AgentAppCommand(
                            screen: screen,
                            action: AgentScreenAction.open,
                          ),
                        ),
                        onBank: () => unawaited(openBankReading(_host(), ref)),
                        onOpenVoice: () =>
                            unawaited(showZadVoiceSheet(_host())),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final stage = ref.watch(petStageProvider);
    return Stack(
      children: <Widget>[
        NotificationListener<ScrollNotification>(
          onNotification: (n) => _onScroll(stage, n),
          child: widget.child,
        ),
        Positioned.fill(child: Overlay(initialEntries: <OverlayEntry>[_entry])),
      ],
    );
  }
}
