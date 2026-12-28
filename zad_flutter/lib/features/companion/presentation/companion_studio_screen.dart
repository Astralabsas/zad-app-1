/// «رفيق زاد» as a world: the garden scene with the posed companion, its
/// level, seeds and streak, the day's three tasks, the weekly challenge, the
/// road to its next stage, the wardrobe (characters, outfits, backgrounds —
/// wear, or buy with seeds or on Google Play), the seed shop and the invite
/// code. «ربّت على زادو» is docked in the thumb zone.
///
/// The server owns every number and every unlock; the screen re-reads it on
/// open and after each action. In kids mode nothing is for sale: a child can
/// wear what is owned, never buy.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:zad/core/data/network_error.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/components/zad_art_loading.dart';
import 'package:zad/core/design/components/zad_empty_state.dart';
import 'package:zad/core/design/components/zad_field_dialog.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_motion.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/companion/presentation/companion_world_scene.dart';
import 'package:zad/shared/billing/data/play_billing.dart';
import 'package:zad/shared/companion/application/companion_controller.dart';
import 'package:zad/shared/companion/domain/companion_catalog.dart';
import 'package:zad/shared/companion/domain/companion_offers.dart';
import 'package:zad/shared/companion/domain/companion_status.dart';
import 'package:zad/shared/companion/presentation/companion_text.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/orb/application/orb_accessory_controller.dart';
import 'package:zad/shared/orb/application/orb_occasion_controller.dart';
import 'package:zad/shared/orb/application/pet_sound.dart';
import 'package:zad/shared/orb/domain/companion_state.dart';
import 'package:zad/shared/orb/domain/orb_accessory.dart';
import 'package:zad/shared/orb/domain/orb_occasion.dart';
import 'package:zad/shared/orb/presentation/companion_orb.dart';
import 'package:zad/shared/worlds/art/art.dart';
import 'package:zad/shared/worlds/world_card.dart';
import 'package:zad/shared/worlds/world_row.dart';
import 'package:zad/shared/worlds/world_scaffold.dart';
import 'package:zad/shared/worlds/zad_world.dart';

/// Opens the studio.
Future<void> showCompanionStudio(BuildContext context) => Navigator.of(context)
    .push<void>(
      MaterialPageRoute<void>(builder: (_) => const CompanionStudioScreen()),
    );

/// An item's name in the customer's language. The first shelf's names are the
/// catalog's own; the seeds-only shelf's are in the ARB files.
String companionItemName(ZadL10n l, String id, String fallback) => switch (id) {
  'tamra' => l.compItemTamra,
  'rumman' => l.compItemRumman,
  'ghayma' => l.compItemGhayma,
  'round_glasses' => l.compItemRoundGlasses,
  'bow_tie' => l.compItemBowTie,
  'headphones' => l.compItemHeadphones,
  'crown' => l.compItemCrown,
  'sea' => l.compItemSea,
  'desert' => l.compItemDesert,
  'space' => l.compItemSpace,
  'sunglasses' => l.compItemSunglasses,
  'winter_hat' => l.compItemWinterHat,
  'chef_hat' => l.compItemChefHat,
  'shemagh' => l.compItemShemagh,
  'grad_cap' => l.compItemGradCap,
  'morning' => l.compItemMorning,
  'night' => l.compItemNight,
  'garden' => l.compItemGarden,
  'kitchen' => l.compItemKitchen,
  'stars' => l.compItemStars,
  'shilla' => l.compItemShilla,
  _ => _personaName(l, id) ?? fallback,
};

String? _personaName(ZadL10n l, String id) {
  for (final p in CompanionPersona.values) {
    if (p.id == id) return companionName(l, p);
  }
  return null;
}

String _accessoryName(ZadL10n l, OrbAccessory a) => switch (a) {
  OrbAccessory.none => l.compNone,
  OrbAccessory.bow => l.compAccBow,
  OrbAccessory.glasses => l.compAccGlasses,
  OrbAccessory.flower => l.compAccFlower,
  OrbAccessory.crown => l.compItemCrown,
};

/// What opens [o], said plainly; null for a free item or one seeds buy.
String? _howToOpen(ZadL10n l, CompanionOffer o) => switch (o.unlock) {
  OfferUnlock.free || OfferUnlock.seeds => null,
  OfferUnlock.level => l.compOpenLevel(o.unlockValue ?? 0),
  OfferUnlock.invite => l.compOpenInvite(o.unlockValue ?? 1),
  OfferUnlock.plus => l.compOpenPlus,
  OfferUnlock.season =>
    o.season == 'ramadan' ? l.compOpenRamadan : l.compOpenEid,
};

/// What a character says about itself, in the same way.
String companionPersonaLine(ZadL10n l, CompanionPersona p) => switch (p) {
  CompanionPersona.tamra => l.compLineTamra,
  CompanionPersona.rumman => l.compLineRumman,
  CompanionPersona.ghayma => l.compLineGhayma,
  CompanionPersona.zado => l.compLineZado,
  CompanionPersona.basbous => l.compLineBasbous,
  CompanionPersona.fella => l.compLineFella,
  CompanionPersona.felfool => l.compLineFelfool,
  CompanionPersona.mishmish => l.compLineMishmish,
  CompanionPersona.toota => l.compLineToota,
  CompanionPersona.fanoos => l.compLineFanoos,
  CompanionPersona.maamoul => l.compLineMaamoul,
};

/// The invite message.
String companionInviteText(ZadL10n l, String code) => l.compInviteText(code);

/// The studio.
class CompanionStudioScreen extends ConsumerStatefulWidget {
  /// Creates it.
  const new({super.key});

  @override
  ConsumerState<CompanionStudioScreen> createState() =>
      _CompanionStudioScreenState();
}

class _CompanionStudioScreenState extends ConsumerState<CompanionStudioScreen> {
  static const String _takeOffBusy = '_take_off';
  static const String _inviteBusy = '_invite';
  static const String _saveEditorBusy = '_save_editor';

  OfferKind _tab = OfferKind.persona;
  CompanionState _mood = CompanionState.happy;
  String? _busy;
  Timer? _moodReset;
  StreamSubscription<BillingResult>? _billed;
  CompanionPersona? _draftPersona;
  CompanionOutfit? _draftOutfit;
  OrbAccessory? _draftAccessory;
  CompanionBackground? _draftBackground;
  bool _previewWinterCap = false;

  @override
  void initState() {
    super.initState();
    unawaited(ref.read(companionProvider.notifier).refreshIfStale());
  }

  @override
  void dispose() {
    _moodReset?.cancel();
    unawaited(_billed?.cancel());
    super.dispose();
  }

  /// Google Play: a character, an outfit, a background, a seed pack, or every
  /// character at once. The server grants it once Google confirms.
  Future<void> _pay(String product) async {
    if (_busy != null) return;
    final l = context.l10n;
    final billing = ref.read(playBillingProvider);
    // Purchases finished from an earlier session are the shell's to announce.
    _billed ??= billing.results.where((r) => !r.earlier).listen((r) {
      if (!mounted) return;
      _say(r.message);
      if (r.granted) {
        playPetSound(PetSound.celebrationTrill);
        unawaited(ref.read(companionProvider.notifier).refresh());
      }
    });
    setState(() => _busy = product);
    final BillingOutcome outcome;
    try {
      outcome = await billing
          .buy(product)
          .timeout(kScreenReadTimeout, onTimeout: () => BillingOutcome.failed);
    } on Object {
      if (mounted) _say(l.compPlayFailed);
      return;
    } finally {
      if (mounted) setState(() => _busy = null);
    }
    if (!mounted) return;
    switch (outcome) {
      case BillingOutcome.started:
        return;
      case BillingOutcome.unavailable:
        _say(l.compPlayUnavailable);
      case BillingOutcome.notOnPlay:
        _say(l.compPlayNotOnPlay);
      case BillingOutcome.failed:
        _say(l.compPlayFailed);
    }
  }

  void _pet() {
    playPetSound(PetSound.cuteSqueak);
    ref.read(companionProvider.notifier).wakeUp();
    setState(() => _mood = CompanionState.celebrating);
    _moodReset?.cancel();
    _moodReset = Timer(const Duration(milliseconds: 1600), () {
      if (mounted) setState(() => _mood = CompanionState.happy);
    });
  }

  void _say(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _wear(CompanionOffer o) async {
    if (_busy != null) return;
    setState(() => _busy = o.id);
    try {
      await _equipAndReport(o);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _equipAndReport(CompanionOffer o) async {
    final r = await ref.read(companionProvider.notifier).equip(o.id);
    if (!mounted) return;
    if (r.ok) {
      playPetSound(PetSound.happyChirp);
      setState(() {
        switch (o.kind) {
          case OfferKind.persona:
            _draftPersona = null;
          case OfferKind.outfit:
            _draftOutfit = null;
          case OfferKind.background:
            _draftBackground = null;
        }
      });
    } else {
      _say(_reason(r.reason));
    }
  }

  Future<void> _takeOff() async {
    if (_busy != null) return;
    setState(() => _busy = _takeOffBusy);
    try {
      final r = await ref.read(companionProvider.notifier).equip('none');
      if (!mounted) return;
      if (r.ok) {
        setState(() => _draftOutfit = null);
      } else {
        _say(_reason(r.reason));
      }
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  void _resetEditor() {
    setState(() {
      _draftPersona = null;
      _draftOutfit = null;
      _draftAccessory = null;
      _draftBackground = null;
      _previewWinterCap = false;
    });
  }

  void _applyPreset(CompanionOutfitPreset p) {
    setState(() {
      _draftPersona = p.persona;
      _draftOutfit = p.outfit;
      _draftAccessory = p.accessory;
      if (p.background != null) _draftBackground = p.background;
    });
  }

  Future<void> _saveEditor(CompanionStatus s) async {
    if (_busy != null) return;
    final l = context.l10n;
    final nextPersona = _draftPersona ?? s.persona;
    final nextOutfit = _draftOutfit ?? s.outfit;
    final nextBackground = _draftBackground ?? s.background;
    if (nextPersona != s.persona && !s.owns(nextPersona.id)) {
      _say(l.compReasonNotOwned);
      return;
    }
    if (nextOutfit != s.outfit &&
        nextOutfit != CompanionOutfit.none &&
        !s.owns(nextOutfit.id)) {
      _say(l.compReasonNotOwned);
      return;
    }
    if (nextBackground != s.background && !s.owns(nextBackground.id)) {
      _say(l.compReasonNotOwned);
      return;
    }
    final toEquip = <String>[
      if (nextPersona != s.persona) nextPersona.id,
      if (nextOutfit != s.outfit) nextOutfit.id,
      if (nextBackground != s.background) nextBackground.id,
    ];
    if (toEquip.isEmpty) {
      _resetEditor();
      return;
    }
    setState(() => _busy = _saveEditorBusy);
    try {
      final notifier = ref.read(companionProvider.notifier);
      for (final item in toEquip) {
        final r = await notifier.equip(item);
        if (!mounted) return;
        if (!r.ok) {
          _say(_reason(r.reason));
          return;
        }
      }
      playPetSound(PetSound.happyChirp);
      _resetEditor();
      _say(l.prfSaved);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _buy(CompanionOffer o) async {
    if (_busy != null) return;
    final l = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.compBuyTitle(companionItemName(l, o.id, o.name))),
        content: Text(l.compBuyBody(o.seedPrice ?? 0)),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l.compBuyNo),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l.compBuyYes),
          ),
        ],
      ),
    );
    if (ok != true || !mounted || _busy != null) return;
    setState(() => _busy = o.id);
    try {
      final r = await ref.read(companionProvider.notifier).buy(o.id);
      if (!mounted) return;
      if (r.ok) {
        playPetSound(PetSound.celebrationTrill);
        _say(l.compBought(companionItemName(l, o.id, o.name)));
        await _equipAndReport(o);
      } else {
        _say(
          r.reason == 'not_enough'
              ? l.compMissing('${r.missing ?? ''}')
              : _reason(r.reason),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _enterCode() async {
    if (_busy != null) return;
    final l = context.l10n;
    final code = await showFieldDialog<String>(
      context: context,
      initial: const <String>[''],
      builder: (context, fields) => AlertDialog(
        title: Text(l.compCodeTitle),
        content: TextField(
          controller: fields.first,
          autofocus: true,
          textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(hintText: 'ZAD-XXXX-XXXX'),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l.compCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, fields.first.text),
            child: Text(l.compConfirm),
          ),
        ],
      ),
    );
    if (code == null || code.trim().isEmpty || !mounted || _busy != null) {
      return;
    }
    setState(() => _busy = _inviteBusy);
    try {
      final r = await ref.read(companionProvider.notifier).claimInvite(code);
      if (!mounted) return;
      _say(r.ok ? l.compCodeOk : _reason(r.reason));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  String _reason(String? r) {
    final l = context.l10n;
    return switch (r) {
      'not_owned' => l.compReasonNotOwned,
      'owned' => l.compReasonOwned,
      'out_of_season' => l.compReasonSeason,
      'not_for_seeds' => l.compReasonNotForSeeds,
      'wrong_code' => l.compReasonWrongCode,
      'already_claimed' => l.compReasonClaimed,
      'too_late' => l.compReasonTooLate,
      'too_many' => l.compReasonTooMany,
      _ => l.compReasonOffline,
    };
  }

  String _stateLine(CompanionStatus s, CompanionLook look) {
    final l = context.l10n;
    if (look.asleep) return l.compStateAsleep(companionName(l, look.persona));
    final left = 3 - s.missions.done;
    return left > 0
        ? l.compStateMissions(left)
        : l.compStateAllDone(companionName(l, look.persona));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final async = ref.watch(companionProvider);
    final s = async.value;
    final look = ref.watch(companionLookProvider) ?? s?.look;
    final kids = ref.watch(kidsModeActiveProvider);
    final awake = look != null && !look.asleep;

    final season = ref.watch(companionSeasonProvider);
    final savedAccessory = ref.watch(orbAccessoryProvider);
    final savedOccasion = ref.watch(orbOccasionProvider);
    final List<Widget> slivers;
    if (s == null) {
      slivers = <Widget>[
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: ZadSpacing.gutter),
          sliver: SliverToBoxAdapter(
            child: async.isLoading
                ? ZadArtLoading(art: ZadArt.icon(ZadIconArt.heart, size: 64))
                : ZadEmptyState(
                    icon: Icons.pets_rounded,
                    title: l.compUnreachableTitle,
                    message: isNetworkError(async.error)
                        ? l.compUnreachableMsg
                        : l.compEmptyMsg,
                    action: TextButton(
                      onPressed: () => ref.invalidate(companionProvider),
                      child: Text(l.compRetry),
                    ),
                  ),
          ),
        ),
      ];
    } else {
      final items = companionOffers.where((o) => o.kind == _tab).toList();
      final editPersona = _draftPersona ?? s.persona;
      final editOutfit = _draftOutfit ?? s.outfit;
      final editAccessory = _draftAccessory ?? savedAccessory;
      final editBackground = _draftBackground ?? s.background;
      final editOccasion = _previewWinterCap
          ? const OrbOccasion(OrbOccasionLook.winterCap)
          : savedOccasion;
      final hasServerChanges =
          editPersona != s.persona ||
          editOutfit != s.outfit ||
          editBackground != s.background;
      final hasDraftChanges =
          hasServerChanges ||
          editAccessory != savedAccessory ||
          _previewWinterCap;
      slivers = <Widget>[
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: ZadSpacing.gutter),
          sliver: SliverToBoxAdapter(
            child: _StudioHeader(
              status: s,
              look: look ?? s.look,
              tab: _tab,
              busy: _busy,
              editor: _OutfitEditorCard(
                status: s,
                mood: awake ? _mood : CompanionState.idle,
                persona: editPersona,
                outfit: editOutfit,
                accessory: editAccessory,
                background: editBackground,
                occasion: editOccasion,
                winterCapPreview: _previewWinterCap,
                hasDraftChanges: hasDraftChanges,
                hasServerChanges: hasServerChanges,
                busy: _busy == _saveEditorBusy,
                locked: _busy != null,
                onPet: _pet,
                onPreset: _applyPreset,
                onPersona: (p) => setState(() => _draftPersona = p),
                onOutfit: (o) => setState(() => _draftOutfit = o),
                onAccessory: (a) => setState(() => _draftAccessory = a),
                onWinterCap: (v) => setState(() => _previewWinterCap = v),
                onReset: _resetEditor,
                onSave: () => _saveEditor(s),
              ),
              onTab: (k) => setState(() => _tab = k),
              onTakeOff: _takeOff,
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: ZadSpacing.gutter),
          sliver: SliverGrid.builder(
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 180,
              mainAxisSpacing: ZadSpacing.md,
              crossAxisSpacing: ZadSpacing.md,
              mainAxisExtent: 252,
            ),
            itemCount: items.length,
            itemBuilder: (context, i) {
              final o = items[i];
              return _ItemCard(
                offer: o,
                status: s,
                owned: s.owns(o.id),
                worn: _worn(s, o),
                busy:
                    _busy == o.id ||
                    _busy == ZadPlayProducts.companionItem(o.id),
                canBuy: !kids && (o.season == null || o.season == season),
                onWear: () => _wear(o),
                onBuy: () => _buy(o),
                onPay: () => _pay(ZadPlayProducts.companionItem(o.id)),
              );
            },
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: ZadSpacing.gutter),
          sliver: SliverToBoxAdapter(
            child: _StudioFooter(
              status: s,
              kids: kids,
              busy: _busy,
              onPay: _pay,
              onEnterCode: _enterCode,
            ),
          ),
        ),
      ];
    }

    final name = companionName(context.l10n, look?.persona);
    final dock = s == null
        ? null
        : PositionedDirectional(
            start: ZadSpacing.lg,
            end: ZadSpacing.lg,
            bottom: ZadSpacing.md,
            child: SafeArea(
              child: FilledButton.icon(
                key: const ValueKey<String>('comp-pet'),
                onPressed: _pet,
                style: FilledButton.styleFrom(
                  backgroundColor: ZadWorld.comp.color,
                  foregroundColor: ZadColors.ink,
                  minimumSize: const Size.fromHeight(52),
                  elevation: 4,
                ),
                icon: ZadArt.icon(ZadIconArt.sprout, size: 24),
                label: Text(
                  l.compPet(name),
                  style: ZadType.labelLarge.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
          );

    return Scaffold(
      backgroundColor: ZadColors.canvasMid,
      body: SafeArea(
        bottom: false,
        child: ZadWorldScaffold(
          world: ZadWorld.comp,
          showBack: true,
          eyebrow: s == null ? null : l.compEyebrow(s.level),
          title: l.worldLabelComp,
          stateLine: s == null || look == null ? null : _stateLine(s, look),
          scene: (loop) => CompanionWorldScene(
            loop,
            background: s?.background ?? CompanionBackground.morning,
            awake: awake,
          ),
          zado: ZadWorldZado(
            left: 140,
            top: 36,
            state: awake ? _mood : CompanionState.idle,
          ),
          onRefresh: () => ref.read(companionProvider.notifier).refresh(),
          dockHeight: dock == null ? 0 : 80,
          overlay: dock,
          slivers: slivers,
        ),
      ),
    );
  }

  static bool _worn(CompanionStatus status, CompanionOffer o) =>
      switch (o.kind) {
        OfferKind.persona => status.persona.id == o.id,
        OfferKind.outfit => status.outfit.id == o.id,
        OfferKind.background => status.background.id == o.id,
      };
}

class _StudioHeader extends StatelessWidget {
  const new({
    required this.status,
    required this.look,
    required this.tab,
    required this.busy,
    required this.editor,
    required this.onTab,
    required this.onTakeOff,
  });

  final CompanionStatus status;
  final CompanionLook look;
  final OfferKind tab;
  final String? busy;
  final Widget editor;
  final ValueChanged<OfferKind> onTab;
  final VoidCallback onTakeOff;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final s = status;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _LevelCard(status: s, look: look),
        const SizedBox(height: ZadSpacing.md),
        _Missions(status: s),
        if (s.week case final week?) ...<Widget>[
          const SizedBox(height: ZadSpacing.md),
          _WeekChallenge(week: week),
        ],
        const SizedBox(height: ZadSpacing.md),
        _Evolution(status: s),
        const SizedBox(height: ZadSpacing.md),
        editor,
        const SizedBox(height: ZadSpacing.xl),
        Text(
          l.compWardrobe,
          style: ZadType.titleMedium.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: ZadSpacing.sm),
        SegmentedButton<OfferKind>(
          segments: <ButtonSegment<OfferKind>>[
            ButtonSegment<OfferKind>(
              value: OfferKind.persona,
              label: Text(l.compTabPersona),
            ),
            ButtonSegment<OfferKind>(
              value: OfferKind.outfit,
              label: Text(l.compTabOutfit),
            ),
            ButtonSegment<OfferKind>(
              value: OfferKind.background,
              label: Text(l.compTabBackground),
            ),
          ],
          selected: <OfferKind>{tab},
          showSelectedIcon: false,
          onSelectionChanged: (v) => onTab(v.first),
        ),
        const SizedBox(height: ZadSpacing.md),
        if (tab == OfferKind.outfit && s.outfit != CompanionOutfit.none)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: busy != null ? null : onTakeOff,
              icon: const Icon(Icons.close_rounded),
              label: Text(
                l.compTakeOff(
                  companionItemName(l, s.outfit.id, s.outfit.label),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _StudioFooter extends StatelessWidget {
  const new({
    required this.status,
    required this.kids,
    required this.busy,
    required this.onPay,
    required this.onEnterCode,
  });

  final CompanionStatus status;
  final bool kids;
  final String? busy;
  final Future<void> Function(String product) onPay;
  final VoidCallback onEnterCode;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (!kids) ...<Widget>[
          const SizedBox(height: ZadSpacing.xl),
          _SeedShop(busy: busy, onPay: onPay),
          const SizedBox(height: ZadSpacing.md),
          _Invite(status: status, busy: busy != null, onEnterCode: onEnterCode),
        ],
        const SizedBox(height: ZadSpacing.xl),
        const _HowToEarn(),
      ],
    );
  }
}

class _LevelCard extends StatelessWidget {
  const new({required this.status, required this.look});

  final CompanionStatus status;
  final CompanionLook look;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final s = status;
    const green = ZadColors.green700;
    return ZadWorldCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          ZadWorldRow(
            leading: ZadWorldTile(
              color: ZadWorld.comp.color,
              child: ZadArt.icon(ZadIconArt.sprout, size: 28),
            ),
            title:
                '${l.compLevel(s.level)} · ${companionStageName(l, s.stage)}',
            subtitle: look.asleep
                ? l.compAsleepLine
                : companionPersonaLine(l, look.persona),
            stateColor: green,
            progress: s.levelProgress,
            trailing: Padding(
              padding: const EdgeInsetsDirectional.only(start: ZadSpacing.sm),
              child: Text(
                l.compXpOf(s.levelXp, s.levelNeed),
                textDirection: TextDirection.ltr,
                style: ZadType.labelLarge.copyWith(color: ZadColors.inkMuted),
              ),
            ),
          ),
          const SizedBox(height: ZadSpacing.md),
          Row(
            children: <Widget>[
              _Stat(
                art: ZadIconArt.flame,
                value: '${s.streak}',
                label: l.compStatStreak,
              ),
              _Stat(
                art: ZadIconArt.seed,
                value: '${s.seeds}',
                label: l.compStatSeeds,
              ),
              _Stat(
                art: ZadIconArt.star,
                value: '${s.missions.xpToday}',
                label: l.compStatToday,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const new({required this.art, required this.value, required this.label});

  final ZadIconArt art;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            ZadArt.icon(art, size: 22),
            const SizedBox(width: ZadSpacing.xs),
            Text(value, style: ZadType.titleMedium),
          ],
        ),
        Text(
          label,
          textAlign: TextAlign.center,
          style: ZadType.labelSmall.copyWith(color: ZadColors.inkMuted),
        ),
      ],
    ),
  );
}

class _Missions extends StatelessWidget {
  const new({required this.status});

  final CompanionStatus status;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final m = status.missions;
    Widget row({required bool done, required String text, required int xp}) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: ZadSpacing.xs),
          child: Row(
            children: <Widget>[
              AnimatedSwitcher(
                duration: ZadDuration.quick,
                child: Icon(
                  done
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  key: ValueKey<bool>(done),
                  color: done ? ZadColors.green600 : ZadColors.textTertiary,
                ),
              ),
              const SizedBox(width: ZadSpacing.sm),
              Expanded(
                child: Text(
                  text,
                  style: ZadType.bodyMedium.copyWith(
                    decoration: done ? TextDecoration.lineThrough : null,
                    color: done ? ZadColors.inkMuted : ZadColors.ink,
                  ),
                ),
              ),
              Text(
                l.compXpGain(xp),
                style: ZadType.labelMedium.copyWith(color: ZadColors.inkMuted),
              ),
              const SizedBox(width: ZadSpacing.xs),
              ZadArt.icon(ZadIconArt.star, size: 16),
            ],
          ),
        );
    return ZadWorldCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  l.compMissionsTitle,
                  style: ZadType.titleMedium.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                '${m.done}/3',
                style: ZadType.labelLarge.copyWith(color: ZadColors.green700),
              ),
            ],
          ),
          const SizedBox(height: ZadSpacing.xs),
          row(done: m.logged, text: l.compMissionLog, xp: 10),
          row(done: m.home, text: l.compMissionHome, xp: 5),
          row(done: m.scanned, text: l.compMissionScan, xp: 20),
          const SizedBox(height: ZadSpacing.xs),
          Text(
            m.done == 3 ? l.compMissionsAllDone(15) : l.compMissionsReward(15),
            style: ZadType.bodySmall.copyWith(
              color: m.done == 3 ? ZadColors.green700 : ZadColors.inkMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _Evolution extends StatelessWidget {
  const new({required this.status});

  final CompanionStatus status;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final s = status;
    final nextLevel = s.nextStageLevel;
    final nextDays = s.nextStageDays;
    final next = s.stage.index < CompanionStage.values.length - 1
        ? CompanionStage.at(s.stage.index + 1)
        : null;
    final wait = <String>[
      if (nextLevel != null && s.level < nextLevel) l.compNeedLevel(nextLevel),
      if (nextDays != null && s.ageDays < nextDays)
        l.compNeedAge(nextDays, nextDays - s.ageDays),
    ];
    return ZadWorldCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            l.compJourney(companionName(l, s.persona)),
            style: ZadType.titleMedium.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: ZadSpacing.md),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              for (final st in CompanionStage.values)
                Opacity(
                  opacity: st.index <= s.stage.index ? 1 : 0.35,
                  child: Column(
                    children: <Widget>[
                      CompanionOrb(
                        state: CompanionState.idle,
                        look: s.look.copyWith(stage: st, asleep: false),
                        size: 48,
                        animated: false,
                      ),
                      Text(
                        companionStageName(l, st),
                        style: ZadType.labelSmall.copyWith(
                          fontWeight: st == s.stage
                              ? FontWeight.w800
                              : FontWeight.w500,
                          color: st == s.stage
                              ? ZadColors.green700
                              : ZadColors.inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: ZadSpacing.md),
          Text(
            next == null
                ? l.compMaxStage(companionName(l, s.persona))
                : wait.isEmpty
                ? l.compSoon(companionStageName(l, next))
                : l.compNeeds(
                    companionStageName(l, next),
                    wait.join(l.compNeedJoin),
                  ),
            style: ZadType.bodyMedium.copyWith(color: ZadColors.inkMuted),
          ),
        ],
      ),
    );
  }
}

class _ItemCard extends StatelessWidget {
  const new({
    required this.offer,
    required this.status,
    required this.owned,
    required this.worn,
    required this.busy,
    required this.canBuy,
    required this.onWear,
    required this.onBuy,
    required this.onPay,
  });

  final CompanionOffer offer;
  final CompanionStatus status;
  final bool owned;
  final bool worn;
  final bool busy;
  final bool canBuy;
  final VoidCallback onWear;
  final VoidCallback onBuy;
  final VoidCallback onPay;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final o = offer;
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final preview = switch (o.kind) {
      OfferKind.persona => CompanionOrb(
        state: CompanionState.idle,
        look: CompanionLook(
          persona: CompanionPersona.byId(o.id),
          stage: status.stage,
        ),
        size: 86,
        animated: worn && !still,
      ),
      OfferKind.outfit => CompanionOrb(
        state: CompanionState.idle,
        look: status.look.copyWith(
          outfit: CompanionOutfit.byId(o.id),
          asleep: false,
        ),
        size: 86,
        animated: false,
      ),
      // The painted shelf shows its picture, not just its two colours.
      OfferKind.background when CompanionBackground.byId(o.id).painted =>
        ClipOval(
          child: SizedBox.square(
            dimension: 86,
            child: FittedBox(
              fit: BoxFit.cover,
              child: RepaintBoundary(
                child: CustomPaint(
                  size: const Size(430, 226),
                  painter: CompanionWorldScene(
                    const AlwaysStoppedAnimation<double>(0.25),
                    background: CompanionBackground.byId(o.id),
                    awake: false,
                  ),
                ),
              ),
            ),
          ),
        ),
      OfferKind.background => Container(
        width: 86,
        height: 86,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: CompanionBackground.byId(o.id).colors,
          ),
        ),
      ),
    };
    final hint = _howToOpen(l, o);
    final affordable = (o.seedPrice ?? 1 << 30) <= status.seeds;
    Widget action;
    if (busy) {
      action = const SizedBox(
        height: 36,
        child: Center(
          child: SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    } else if (worn) {
      action = _Pill(text: l.compWorn, icon: Icons.check_rounded, strong: true);
    } else if (owned) {
      action = SizedBox(
        width: double.infinity,
        height: 44,
        child: OutlinedButton(onPressed: onWear, child: Text(l.compWear)),
      );
    } else if (o.seedPrice != null && canBuy) {
      action = SizedBox(
        width: double.infinity,
        height: 44,
        child: FilledButton.tonal(
          key: ValueKey<String>('buy-${o.id}'),
          onPressed: onBuy,
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: ZadSpacing.sm),
          ),
          // A five-figure price is wider than a narrow card.
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                ZadArt.icon(ZadIconArt.seed, size: 18),
                const SizedBox(width: ZadSpacing.xs),
                Text(
                  '${o.seedPrice}',
                  style: TextStyle(
                    color: affordable ? null : ZadColors.inkMuted,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    } else {
      action = _Pill(text: l.compLocked, icon: Icons.lock_outline_rounded);
    }
    return Container(
      padding: const EdgeInsets.all(ZadSpacing.md),
      decoration: BoxDecoration(
        color: ZadColors.surface,
        borderRadius: BorderRadius.circular(ZadRadii.card),
        border: Border.all(
          color: worn ? ZadColors.green600 : ZadColors.hairline,
          width: worn ? 2 : 1,
        ),
      ),
      child: Column(
        children: <Widget>[
          Expanded(
            child: Center(
              child: owned ? preview : Opacity(opacity: 0.55, child: preview),
            ),
          ),
          Text(
            companionItemName(l, o.id, o.name),
            style: ZadType.titleSmall.copyWith(fontWeight: FontWeight.w800),
          ),
          SizedBox(
            height: 18,
            child: Text(
              owned ? '' : (hint ?? ''),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ZadType.bodySmall.copyWith(color: ZadColors.inkMuted),
            ),
          ),
          const SizedBox(height: ZadSpacing.xs),
          action,
          if (!owned && !busy && canBuy && o.usdPrice != null)
            SizedBox(
              height: 32,
              child: TextButton(
                onPressed: onPay,
                child: Text(
                  l.compOrUsd('\$${o.usdPrice!.toStringAsFixed(2)}'),
                  style: ZadType.labelMedium,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const new({required this.text, required this.icon, this.strong = false});

  final String text;
  final IconData icon;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final color = strong ? ZadColors.green700 : ZadColors.inkMuted;
    return Container(
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: strong ? ZadColors.mint50 : ZadColors.surfaceVariant,
        borderRadius: BorderRadius.circular(ZadRadii.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 16, color: color),
          const SizedBox(width: ZadSpacing.xs),
          Text(text, style: ZadType.labelLarge.copyWith(color: color)),
        ],
      ),
    );
  }
}

class _Invite extends StatelessWidget {
  const new({
    required this.status,
    required this.busy,
    required this.onEnterCode,
  });

  final CompanionStatus status;
  final bool busy;
  final VoidCallback onEnterCode;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final s = status;
    return ZadWorldCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            l.compInviteTitle,
            style: ZadType.titleMedium.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: ZadSpacing.xs),
          Text(
            l.compInviteBody,
            style: ZadType.bodySmall.copyWith(color: ZadColors.inkMuted),
          ),
          const SizedBox(height: ZadSpacing.md),
          Row(
            children: <Widget>[
              Expanded(
                child: Container(
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: ZadColors.mint50,
                    borderRadius: BorderRadius.circular(ZadRadii.chip),
                  ),
                  child: Text(
                    s.inviteCode,
                    textDirection: TextDirection.ltr,
                    style: ZadType.titleMedium.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: ZadSpacing.sm),
              IconButton.filledTonal(
                tooltip: l.compInviteCopy,
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: s.inviteCode));
                  if (context.mounted) {
                    ScaffoldMessenger.of(
                      context,
                    ).showSnackBar(SnackBar(content: Text(l.compInviteCopied)));
                  }
                },
                icon: const Icon(Icons.copy_rounded),
              ),
              IconButton.filled(
                tooltip: l.compInviteSend,
                onPressed: () => SharePlus.instance.share(
                  ShareParams(
                    text: companionInviteText(l, s.inviteCode),
                    subject: l.compInviteSubject,
                  ),
                ),
                icon: const Icon(Icons.share_rounded),
              ),
            ],
          ),
          const SizedBox(height: ZadSpacing.sm),
          Text(
            <String>[
              l.compInviteCount(s.invites),
              if (s.invitesPending > 0) l.compInvitePending(s.invitesPending),
            ].join(' · '),
            style: ZadType.labelMedium.copyWith(color: ZadColors.inkMuted),
          ),
          if (s.canClaimInvite) ...<Widget>[
            const SizedBox(height: ZadSpacing.xs),
            TextButton(
              onPressed: busy ? null : onEnterCode,
              child: Text(l.compEnterCode),
            ),
          ],
        ],
      ),
    );
  }
}

class _HowToEarn extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return ZadWorldCard(
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: Material(
          type: MaterialType.transparency,
          child: ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: Text(
              l.compHowTitle,
              style: ZadType.titleMedium.copyWith(fontWeight: FontWeight.w800),
            ),
            children: <Widget>[
              for (final line in <String>[
                l.compHowXp,
                l.compHowSeeds,
                l.compHowAi,
                l.compHowSleep,
                l.compHowKind,
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: ZadSpacing.sm),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      line,
                      style: ZadType.bodyMedium.copyWith(
                        color: ZadColors.inkMuted,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Seeds for money, and every character at once — Google Play.
class _SeedShop extends StatelessWidget {
  const new({required this.busy, required this.onPay});

  final String? busy;
  final Future<void> Function(String product) onPay;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    const packs = <(String, int, String)>[
      ('zad_pet_seeds_500', 500, r'$0.99'),
      ('zad_pet_seeds_2000', 2000, r'$2.99'),
      ('zad_pet_seeds_6000', 6000, r'$6.99'),
    ];
    return ZadWorldCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            l.compSeedShopTitle,
            style: ZadType.titleMedium.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: ZadSpacing.xs),
          Text(
            l.compSeedShopBody,
            style: ZadType.bodySmall.copyWith(color: ZadColors.inkMuted),
          ),
          const SizedBox(height: ZadSpacing.md),
          Row(
            children: <Widget>[
              for (final (id, seeds, price) in packs)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(
                      end: ZadSpacing.sm,
                    ),
                    child: OutlinedButton(
                      key: ValueKey<String>('pack-$seeds'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(56),
                        padding: EdgeInsets.zero,
                      ),
                      onPressed: busy != null ? null : () => onPay(id),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: <Widget>[
                              ZadArt.icon(ZadIconArt.seed, size: 16),
                              const SizedBox(width: ZadSpacing.xs),
                              Text(
                                '$seeds',
                                style: ZadType.labelLarge.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                          Text(
                            price,
                            textDirection: TextDirection.ltr,
                            style: ZadType.labelSmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: ZadSpacing.sm),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: FilledButton.tonal(
              onPressed: busy != null
                  ? null
                  : () => onPay(ZadPlayProducts.allCharacters),
              child: Text(l.compAllCharacters(r'$6.99')),
            ),
          ),
        ],
      ),
    );
  }
}

/// «تحدي الأسبوع»: something logged on five days of seven, +100 XP.
class _WeekChallenge extends StatelessWidget {
  const new({required this.week});

  final CompanionWeek week;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final w = week;
    return ZadWorldCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  l.compWeekTitle,
                  style: ZadType.titleMedium.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                l.compXpGain(100),
                style: ZadType.labelLarge.copyWith(
                  color: ZadColors.mustardOchre,
                ),
              ),
              const SizedBox(width: ZadSpacing.xs),
              ZadArt.icon(ZadIconArt.star, size: 18),
            ],
          ),
          const SizedBox(height: ZadSpacing.xs),
          Text(
            w.done
                ? l.compWeekDone(w.days)
                : l.compWeekLeft(w.goal, w.goal - w.days),
            style: ZadType.bodyMedium.copyWith(
              color: w.done ? ZadColors.green700 : ZadColors.inkMuted,
            ),
          ),
          const SizedBox(height: ZadSpacing.sm),
          Row(
            children: <Widget>[
              for (var i = 0; i < w.goal; i++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(
                      end: ZadSpacing.xs,
                    ),
                    child: AnimatedContainer(
                      duration: ZadDuration.quick,
                      height: 8,
                      decoration: BoxDecoration(
                        color: i < w.days
                            ? ZadColors.mustardOchre
                            : ZadColors.surfaceVariant,
                        borderRadius: BorderRadius.circular(ZadRadii.pill),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _OutfitEditorCard extends StatelessWidget {
  const new({
    required this.status,
    required this.mood,
    required this.persona,
    required this.outfit,
    required this.accessory,
    required this.background,
    required this.occasion,
    required this.winterCapPreview,
    required this.hasDraftChanges,
    required this.hasServerChanges,
    required this.busy,
    required this.locked,
    required this.onPet,
    required this.onPreset,
    required this.onPersona,
    required this.onOutfit,
    required this.onAccessory,
    required this.onWinterCap,
    required this.onReset,
    required this.onSave,
  });

  final CompanionStatus status;
  final CompanionState mood;
  final CompanionPersona persona;
  final CompanionOutfit outfit;
  final OrbAccessory accessory;
  final CompanionBackground background;
  final OrbOccasion occasion;
  final bool winterCapPreview;
  final bool hasDraftChanges;
  final bool hasServerChanges;
  final bool busy;
  final bool locked;
  final VoidCallback onPet;
  final ValueChanged<CompanionOutfitPreset> onPreset;
  final ValueChanged<CompanionPersona> onPersona;
  final ValueChanged<CompanionOutfit> onOutfit;
  final ValueChanged<OrbAccessory> onAccessory;
  final ValueChanged<bool> onWinterCap;
  final VoidCallback onReset;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final layers = orbLayers(
      crest: persona.crest,
      outfit: outfit,
      accessory: accessory,
      season: occasion.look,
    );
    final previewLook = CompanionLook(
      persona: persona,
      stage: status.stage,
      outfit: outfit,
    );
    final stageText = background.dark ? Colors.white : ZadColors.ink;
    final summary = <String>[
      companionItemName(l, persona.id, companionName(l, persona)),
      if (outfit != CompanionOutfit.none)
        companionItemName(l, outfit.id, outfit.label),
      if (accessory != OrbAccessory.none && layers.contains(OrbLayer.accessory))
        _accessoryName(l, accessory),
      if (occasion.look == OrbOccasionLook.winterCap &&
          layers.contains(OrbLayer.season))
        '${l.compItemWinterHat} ❄',
    ];
    return ZadWorldCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  '${l.commonEdit} · ${l.compWardrobe}',
                  style: ZadType.titleMedium.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              TextButton.icon(
                key: const ValueKey<String>('editor-reset'),
                onPressed: hasDraftChanges && !locked ? onReset : null,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: Text(l.tasReset),
              ),
            ],
          ),
          const SizedBox(height: ZadSpacing.sm),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: ZadSpacing.md,
              vertical: ZadSpacing.sm,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(ZadRadii.card),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: background.colors,
              ),
            ),
            child: Row(
              children: <Widget>[
                CompanionOrb(
                  key: const ValueKey<String>('editor-preview-orb'),
                  state: mood,
                  look: previewLook,
                  accessory: accessory,
                  occasion: occasion,
                  size: 108,
                  animated: !still,
                  onTap: onPet,
                ),
                const SizedBox(width: ZadSpacing.md),
                Expanded(
                  child: Wrap(
                    spacing: ZadSpacing.xs,
                    runSpacing: ZadSpacing.xs,
                    children: <Widget>[
                      for (final label in summary)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: ZadSpacing.sm,
                            vertical: ZadSpacing.xs,
                          ),
                          decoration: BoxDecoration(
                            color: stageText.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(ZadRadii.pill),
                          ),
                          child: Text(
                            label,
                            style: ZadType.labelSmall.copyWith(
                              color: stageText,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: ZadSpacing.sm),
          _EditorStrip(
            icon: Icons.auto_awesome_rounded,
            children: <Widget>[
              for (final p in companionOutfitPresets)
                ActionChip(
                  key: ValueKey<String>('editor-preset-${p.id}'),
                  avatar: CompanionOrb(
                    state: CompanionState.idle,
                    look: CompanionLook(
                      persona: p.persona,
                      stage: status.stage,
                      outfit: p.outfit,
                    ),
                    accessory: p.accessory,
                    size: 24,
                    animated: false,
                  ),
                  label: Text(
                    '${companionName(l, p.persona)}'
                    ' · '
                    '${companionItemName(l, p.outfit.id, p.outfit.label)}',
                  ),
                  onPressed: locked ? null : () => onPreset(p),
                ),
            ],
          ),
          const SizedBox(height: ZadSpacing.xs),
          _EditorStrip(
            icon: Icons.face_rounded,
            children: <Widget>[
              for (final p in CompanionPersona.values)
                _EditorChip(
                  chipKey: ValueKey<String>('editor-skin-${p.id}'),
                  label: companionItemName(l, p.id, companionName(l, p)),
                  selected: p == persona,
                  locked: !status.owns(p.id),
                  dotColor: p.body,
                  onTap: locked ? null : () => onPersona(p),
                ),
            ],
          ),
          const SizedBox(height: ZadSpacing.xs),
          _EditorStrip(
            icon: Icons.workspace_premium_rounded,
            children: <Widget>[
              _EditorChip(
                chipKey: const ValueKey<String>('editor-hat-none'),
                label: l.compNone,
                selected: !outfit.coversHead,
                locked: false,
                onTap: locked || !outfit.coversHead
                    ? null
                    : () => onOutfit(CompanionOutfit.none),
              ),
              for (final o in CompanionOutfit.headwearItems)
                _EditorChip(
                  chipKey: ValueKey<String>('editor-hat-${o.id}'),
                  label: companionItemName(l, o.id, o.label),
                  selected: o == outfit,
                  locked: !status.owns(o.id),
                  onTap: locked
                      ? null
                      : () => onOutfit(o == outfit ? CompanionOutfit.none : o),
                ),
              FilterChip(
                key: const ValueKey<String>('editor-ice-cap'),
                avatar: const Icon(Icons.ac_unit_rounded, size: 16),
                label: Text('${l.compItemWinterHat} ❄'),
                selected: winterCapPreview,
                onSelected: locked ? null : onWinterCap,
              ),
            ],
          ),
          const SizedBox(height: ZadSpacing.xs),
          _EditorStrip(
            icon: Icons.visibility_rounded,
            children: <Widget>[
              for (final o in CompanionOutfit.eyewearItems)
                _EditorChip(
                  chipKey: ValueKey<String>('editor-eyewear-${o.id}'),
                  label: companionItemName(l, o.id, o.label),
                  selected: o == outfit,
                  locked: !status.owns(o.id),
                  onTap: locked
                      ? null
                      : () => onOutfit(o == outfit ? CompanionOutfit.none : o),
                ),
              for (final a in OrbAccessory.values)
                _EditorChip(
                  chipKey: ValueKey<String>('editor-acc-${a.prefValue}'),
                  label: _accessoryName(l, a),
                  selected: a == accessory,
                  locked: false,
                  onTap: locked ? null : () => onAccessory(a),
                ),
            ],
          ),
          const SizedBox(height: ZadSpacing.xs),
          _EditorStrip(
            icon: Icons.checkroom_rounded,
            children: <Widget>[
              _EditorChip(
                chipKey: const ValueKey<String>('editor-outfit-none'),
                label: l.compNone,
                selected: outfit == CompanionOutfit.none,
                locked: false,
                onTap: locked || outfit == CompanionOutfit.none
                    ? null
                    : () => onOutfit(CompanionOutfit.none),
              ),
              for (final o in CompanionOutfit.bodyOutfitItems)
                _EditorChip(
                  chipKey: ValueKey<String>('editor-outfit-${o.id}'),
                  label: companionItemName(l, o.id, o.label),
                  selected: o == outfit,
                  locked: !status.owns(o.id),
                  onTap: locked
                      ? null
                      : () => onOutfit(o == outfit ? CompanionOutfit.none : o),
                ),
            ],
          ),
          const SizedBox(height: ZadSpacing.sm),
          SizedBox(
            height: 44,
            child: FilledButton.icon(
              key: const ValueKey<String>('editor-save'),
              onPressed: hasServerChanges && !locked ? onSave : null,
              icon: busy
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.check_rounded, size: 18),
              label: Text(l.commonSave),
            ),
          ),
        ],
      ),
    );
  }
}

class _EditorStrip extends StatelessWidget {
  const new({required this.icon, required this.children});

  final IconData icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Row(
    children: <Widget>[
      Icon(icon, size: 18, color: ZadColors.inkMuted),
      const SizedBox(width: ZadSpacing.xs),
      Expanded(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: <Widget>[
              for (var i = 0; i < children.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(width: ZadSpacing.xs),
                children[i],
              ],
            ],
          ),
        ),
      ),
    ],
  );
}

class _EditorChip extends StatelessWidget {
  const new({
    required this.chipKey,
    required this.label,
    required this.selected,
    required this.locked,
    required this.onTap,
    this.dotColor,
  });

  final Key chipKey;
  final String label;
  final bool selected;
  final bool locked;
  final VoidCallback? onTap;
  final Color? dotColor;

  @override
  Widget build(BuildContext context) {
    final cb = onTap;
    return ChoiceChip(
      key: chipKey,
      avatar: dotColor == null
          ? locked
                ? const Icon(Icons.lock_outline_rounded, size: 14)
                : null
          : DecoratedBox(
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
              ),
            ),
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(label),
          if (locked && dotColor != null) ...<Widget>[
            const SizedBox(width: ZadSpacing.xs),
            const Icon(Icons.lock_outline_rounded, size: 12),
          ],
        ],
      ),
      selected: selected,
      onSelected: cb == null ? null : (_) => cb(),
    );
  }
}
