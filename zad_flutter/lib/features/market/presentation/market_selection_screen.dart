/// Asking a signed-in account which market it is in.
///
/// Shown by the gate, once, to an account the server has no country for. The
/// Kotlin app asks the same question before sign-in and stores the answer on
/// the phone until there is an account to write it to — which is how two of
/// the four live accounts ended up with a null country after their owners had
/// chosen one. Asking after sign-in means there is always a row to write to.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/components/zad_auth_surfaces.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/market/presentation/market_scene.dart';
import 'package:zad/shared/market/application/market_gate_controller.dart';
import 'package:zad/shared/market/domain/market.dart';
import 'package:zad/shared/market/presentation/market_picker_grid.dart';
import 'package:zad/shared/worlds/world_scaffold.dart';
import 'package:zad/shared/worlds/zad_world.dart';

/// The market picker.
class MarketSelectionScreen extends ConsumerStatefulWidget {
  /// Creates the screen.
  const new({super.key});

  @override
  ConsumerState<MarketSelectionScreen> createState() =>
      _MarketSelectionScreenState();
}

class _MarketSelectionScreenState extends ConsumerState<MarketSelectionScreen> {
  Market? _selected;
  bool _saving = false;

  Future<void> _confirm() async {
    final market = _selected;
    if (market == null || _saving) return;
    setState(() => _saving = true);
    // Not awaited, for the same reason as on the login button: feedback, not
    // a precondition.
    unawaited(HapticFeedback.mediumImpact());
    try {
      await ref.read(marketGateProvider.notifier).choose(market);
    } on Object {
      // Only a failure to save *on the device* lands here — the network is
      // the outbox's business and never reaches this screen.
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(context.l10n.mktSaveFailed)));
      }
    } finally {
      // The gate swaps this screen out on success, so there is usually
      // nothing left to update; on a failure the button comes back.
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // A Scaffold only so the failure snack bar has somewhere to show; the
    // world scaffold below owns the backdrop, and it lifts its own bottom bar
    // above the keyboard.
    return Scaffold(
      backgroundColor: Colors.transparent,
      resizeToAvoidBottomInset: false,
      body: ZadWorldScaffold(
        world: ZadWorld.profile,
        title: context.l10n.mktTitle,
        stateLine: context.l10n.mktState,
        showBack: false,
        showLinks: false,
        stage: Padding(
          padding: const EdgeInsets.symmetric(horizontal: ZadSpacing.gutter),
          child: MarketScene(
            phase: _selected == null ? MarketPhase.picking : MarketPhase.picked,
          ),
        ),
        slivers: <Widget>[
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                ZadSpacing.gutter,
                ZadSpacing.md,
                ZadSpacing.gutter,
                0,
              ),
              child: MarketPickerGrid(
                selected: _selected,
                onSelect: _saving ? null : (m) => setState(() => _selected = m),
              ),
            ),
          ),
        ],
        // Pinned: «متابعة» stays on screen however the page scrolls.
        bottomBar: Padding(
          padding: const EdgeInsets.fromLTRB(
            ZadSpacing.gutter,
            ZadSpacing.sm,
            ZadSpacing.gutter,
            ZadSpacing.md,
          ),
          child: ZadPrimaryButton(
            text: context.l10n.mktContinue,
            enabled: _selected != null,
            loading: _saving,
            onPressed: () => unawaited(_confirm()),
          ),
        ),
      ),
    );
  }
}
