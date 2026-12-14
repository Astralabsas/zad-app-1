/// Kotlin's `TermsOfServiceScreen`: the terms of use, word for word — seven
/// sections under a title and a last-updated line. Legal text, so it is
/// copied, not summarised.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:zad/core/design/components/zad_sheet_hero.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_motion.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/legal/legal_urls.dart';
import 'package:zad/shared/worlds/art/zad_art.dart';
import 'package:zad/shared/worlds/art/zad_art_kinds.dart';

/// Opens the terms.
Future<void> showTermsScreen(BuildContext context) => Navigator.of(context)
    .push<void>(MaterialPageRoute<void>(builder: (_) => const TermsScreen()));

List<(String, String)> _sections(ZadL10n l) => <(String, String)>[
  (l.termsS1Title, l.termsS1Body),
  (l.termsS2Title, l.termsS2Body),
  (l.termsS3Title, l.termsS3Body),
  (l.termsS4Title, l.termsS4Body),
  (l.termsS5Title, l.termsS5Body),
  (l.termsS6Title, l.termsS6Body),
  (l.termsS7Title, l.termsS7Body),
];

/// The terms of use.
class TermsScreen extends StatelessWidget {
  /// Creates the screen.
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final blocks = <Widget>[
      Text(
        context.l10n.termsTitle,
        style: ZadType.headlineMedium.copyWith(
          fontWeight: FontWeight.w700,
          color: ZadColors.green700,
        ),
      ),
      const SizedBox(height: ZadSpacing.sm),
      Text(
        context.l10n.termsUpdated,
        style: ZadType.bodyMedium.copyWith(color: ZadColors.inkMuted),
      ),
      const SizedBox(height: ZadSpacing.xl),
      for (final (title, body) in _sections(context.l10n))
        _Section(title, body),
      // Play wants the privacy policy reachable from inside the app.
      TextButton.icon(
        onPressed: () => unawaited(
          launchUrl(
            Uri.parse(kPrivacyPolicyUrl),
            mode: LaunchMode.externalApplication,
          ),
        ),
        icon: const Icon(Icons.open_in_new),
        label: Text(context.l10n.consentPrivacyLink),
      ),
    ];
    return DecoratedBox(
      decoration: BoxDecoration(gradient: ZadColors.canvas),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: Text(context.l10n.termsAppBar)),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, ZadSpacing.xxl),
          children: <Widget>[
            Center(
              child: ZadSheetHero(
                art: ZadArt.icon(ZadIconArt.shield, size: 64),
              ),
            ),
            const SizedBox(height: ZadSpacing.md),
            // With reduced motion the text is simply there.
            if (MediaQuery.disableAnimationsOf(context))
              ...blocks
            else
              ...blocks
                  .animate(interval: 40.ms)
                  .fadeIn(
                    duration: ZadDuration.enter,
                    curve: ZadCurves.standard,
                  )
                  .moveY(begin: 12, curve: ZadCurves.standard),
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const new(this.title, this.body);

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: ZadSpacing.md),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          title,
          style: ZadType.titleMedium.copyWith(
            fontWeight: FontWeight.w700,
            color: ZadColors.ink,
          ),
        ),
        const SizedBox(height: ZadSpacing.sm),
        Text(
          body,
          style: ZadType.bodyMedium.copyWith(
            color: ZadColors.inkMuted,
            height: 1.6,
          ),
        ),
      ],
    ),
  );
}
