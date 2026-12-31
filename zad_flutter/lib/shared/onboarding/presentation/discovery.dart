/// Discovery (item 59): «أمان وخصوصية بيتك», the optional four-card tour, and
/// «أقدر أعمل إيه؟». Each opens only when asked; none blocks anyone.
///
/// The privacy points say only what is true today: isolation between homes,
/// encryption in transit, sharing off until switched on, no selling, export
/// and deletion. Nothing here may promise more than that.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/onboarding/presentation/explainer_video.dart';
import 'package:zad/shared/worlds/art/zad_art.dart';
import 'package:zad/shared/worlds/art/zad_art_kinds.dart';
import 'package:zad/shared/worlds/zad_world.dart';

Future<T?> _sheet<T>(BuildContext context, Widget child) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(ZadSpacing.gutter),
          child: child,
        ),
      ),
    );

Text _title(String text) => Text(
  text,
  style: ZadType.titleMedium.copyWith(fontWeight: FontWeight.w700),
);

/// «بيتك أمانة».
Future<void> showPrivacyShield(BuildContext context) {
  final l = context.l10n;
  return _sheet<void>(
    context,
    Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _title(l.discPrivacyTitle),
        const SizedBox(height: ZadSpacing.md),
        for (final point in <String>[
          l.discPrivacyIsolated,
          l.discPrivacyTransit,
          l.discPrivacySharing,
          l.discPrivacyNoSale,
          l.discPrivacyControl,
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: ZadSpacing.sm),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                ZadArt.icon(ZadIconArt.shield, size: 20),
                const SizedBox(width: ZadSpacing.sm),
                Expanded(child: Text(point, style: ZadType.bodyMedium)),
              ],
            ),
          ),
        Text(
          l.discPrivacyWhere,
          style: ZadType.bodySmall.copyWith(color: ZadColors.inkMuted),
        ),
        TextButton(
          onPressed: () => unawaited(ZadScreens.showTermsScreen(context)),
          child: Text(l.discPrivacyFull),
        ),
      ],
    ),
  );
}

/// The optional tour: four cards, each with «جرّب».
Future<void> showQuickTour(BuildContext context) =>
    _sheet<void>(context, const _Tour());

class _Tour extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final child = ref.watch(isChildRoleProvider);
    void go(OpenScreen? open) {
      final navigator = Navigator.of(context);
      final under = navigator.context;
      navigator.pop();
      if (open != null) unawaited(open(under));
    }

    Widget card(ZadIconArt art, String title, String body, OpenScreen? open) =>
        Card(
          child: ListTile(
            leading: ZadArt.icon(art, size: 32),
            title: Text(title),
            subtitle: Text(body),
            trailing: TextButton(
              onPressed: () => go(open),
              child: Text(l.discTry),
            ),
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _title(l.discTourTitle),
        const SizedBox(height: ZadSpacing.md),
        if (explainerSpeaks(Localizations.localeOf(context)))
          card(
            ZadIconArt.clapper,
            l.tourVideo,
            l.tourVideoBody,
            showExplainerVideo,
          )
        else
          card(
            ZadIconArt.compass,
            l.tourOpen,
            l.profileTourSubtitle,
            ZadScreens.showGuidedTour,
          ),
        // «جرّب» on the chat card just closes: the box is right there.
        card(ZadIconArt.brain, l.discTourChat, l.discTourChatBody, null),
        card(
          ZadIconArt.pantry,
          l.discTourHome,
          l.discTourHomeBody,
          ZadScreens.worldScreen(ZadWorld.inv),
        ),
        card(
          ZadIconArt.pill,
          l.discTourHealth,
          l.discTourHealthBody,
          ZadScreens.worldScreen(ZadWorld.ph),
        ),
        if (!child)
          card(
            ZadIconArt.cart,
            l.discTourOffers,
            l.discTourOffersBody,
            ZadScreens.showOffersScreen,
          ),
      ],
    );
  }
}

/// «أقدر أعمل إيه؟»: examples; the picked one comes back to be edited and
/// sent by the customer.
Future<String?> showWhatCanI(BuildContext context, {bool child = false}) {
  final l = context.l10n;
  return _sheet<String>(
    context,
    Builder(
      builder: (sheet) {
        Widget example(String text) => ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(text),
          onTap: () => Navigator.of(sheet).pop(text),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _title(l.discWhatCanI),
            const SizedBox(height: ZadSpacing.xs),
            Text(
              l.discSendAnything,
              style: ZadType.bodySmall.copyWith(color: ZadColors.inkMuted),
            ),
            const SizedBox(height: ZadSpacing.sm),
            for (final e in <String>[
              l.discExampleExpense,
              l.discExampleBillPaid,
              l.discExampleShopping,
              l.discExampleMedicine,
              l.discExampleMeal,
              l.discExampleAppointment,
              l.discExampleMonth,
            ])
              example(e),
            if (!child) ...<Widget>[
              const SizedBox(height: ZadSpacing.sm),
              Text(l.discForFamily, style: ZadType.labelLarge),
              for (final e in <String>[
                l.discExampleShare,
                l.familyAskStarter,
                l.discExampleLeft,
              ])
                example(e),
            ],
          ],
        );
      },
    ),
  );
}
