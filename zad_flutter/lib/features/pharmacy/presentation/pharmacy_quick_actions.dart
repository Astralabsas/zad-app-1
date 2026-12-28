/// The pharmacy's other tools, under the medicines: the pharmacy radar, the
/// glucose log, and «حالتي الصحية» with what is declared on it once something
/// is. Every medicine photo starts from the docked «صوّر الدوا»: no door twice.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/glucose/data/health_context_repository.dart';
import 'package:zad/shared/navigation/zad_screens.dart';

/// The row.
class PharmacyQuickActions extends ConsumerWidget {
  /// Creates it.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final declared =
        ref.watch(healthConditionsProvider).value ?? const <String>{};
    final names = <String>[
      for (final (key, name) in <(String, String)>[
        ('allergy', l.hcBadgeAllergy),
        ('diabetes', l.hcBadgeDiabetes),
        ('hypertension', l.hcBadgeHypertension),
        ('pregnancy', l.hcBadgePregnancy),
        ('thyroid', l.hcBadgeThyroid),
        ('cholesterol', l.hcBadgeCholesterol),
        ('asthma', l.hcBadgeAsthma),
        ('heart', l.hcBadgeHeart),
        ('kidney', l.hcBadgeKidney),
      ])
        if (declared.contains(key)) name,
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: ZadSpacing.lg),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _Action(
              icon: Icons.local_pharmacy_outlined,
              label: l.rxTitle,
              onTap: () => ZadScreens.showPharmacyRadar(context),
            ),
            const SizedBox(width: ZadSpacing.sm),
            _Action(
              icon: Icons.water_drop,
              label: l.glTitle,
              onTap: () => ZadScreens.showGlucoseScreen(context),
            ),
            if (names.isNotEmpty) ...<Widget>[
              const SizedBox(width: ZadSpacing.sm),
              _Action(
                icon: Icons.favorite,
                label: l.hcTitle,
                badge: switch (names) {
                  [final first, ...final rest] when rest.isNotEmpty =>
                    '$first +${rest.length}',
                  _ => names.first,
                },
                onTap: () async {
                  await ZadScreens.showHealthContextScreen(context);
                  if (context.mounted) ref.invalidate(healthConditionsProvider);
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const new({
    required this.icon,
    required this.label,
    required this.onTap,
    this.badge,
  });

  final IconData icon;
  final String label;
  final String? badge;
  final Future<void> Function() onTap;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Material(
      color: ZadColors.surface,
      borderRadius: BorderRadius.circular(ZadRadii.card),
      child: InkWell(
        borderRadius: BorderRadius.circular(ZadRadii.card),
        onTap: () => unawaited(onTap()),
        child: Padding(
          padding: const EdgeInsets.all(ZadSpacing.sm),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(icon, color: Theme.of(context).colorScheme.primary),
              const SizedBox(height: ZadSpacing.xs),
              Text(
                label,
                textAlign: TextAlign.center,
                style: ZadType.labelMedium,
              ),
              if (badge case final b?) ...<Widget>[
                const SizedBox(height: ZadSpacing.xs),
                Badge(
                  backgroundColor: ZadColors.terracottaRust,
                  label: Text(b, maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}
