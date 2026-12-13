/// «كارت الطوارئ»: big type, one tap to call, and it still opens with no
/// signal (the saved copy). Read-only; nothing here is a diagnosis.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/emergency/data/emergency_card_repository.dart';

/// Opens the card.
Future<void> showEmergencyCard(BuildContext context) => Navigator.of(context)
    .push<void>(
      MaterialPageRoute<void>(builder: (_) => const EmergencyCardScreen()),
    );

/// The screen.
class EmergencyCardScreen extends ConsumerWidget {
  /// Creates it.
  const new({this.onCall = _dial, super.key});

  /// Places a call; replaced in tests.
  final Future<void> Function(String number) onCall;

  static Future<void> _dial(String number) async {
    try {
      await launchUrl(Uri(scheme: 'tel', path: number));
    } on Object catch (e) {
      debugPrint('emergency call failed: $e');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final result = ref.watch(emergencyCardProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l.emergencyCardTitle)),
      body: result.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => _Unavailable(onCall: onCall),
        data: (r) => r == null
            ? _Unavailable(onCall: onCall)
            : _CardBody(result: r, onCall: onCall),
      ),
    );
  }
}

class _Unavailable extends StatelessWidget {
  const new({required this.onCall});

  final Future<void> Function(String) onCall;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(ZadSpacing.lg),
    child: Center(
      child: Text(
        context.l10n.emergencyCardUnavailable,
        style: Theme.of(context).textTheme.titleLarge,
        textAlign: TextAlign.center,
      ),
    ),
  );
}

String _when(BuildContext context, DateTime utc) {
  final m = MaterialLocalizations.of(context);
  final t = utc.toLocal();
  return '${m.formatShortDate(t)} '
      '${m.formatTimeOfDay(TimeOfDay.fromDateTime(t))}';
}

class _CardBody extends StatelessWidget {
  const new({required this.result, required this.onCall});

  final EmergencyCardResult result;
  final Future<void> Function(String) onCall;

  static String _condition(ZadL10n l, String key) => switch (key) {
    'diabetes' => l.emergencyCardCondDiabetes,
    'hypertension' => l.emergencyCardCondHypertension,
    'allergy' => l.emergencyCardCondAllergy,
    'pregnancy' => l.emergencyCardCondPregnancy,
    _ => key,
  };

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final t = Theme.of(context).textTheme;
    final card = result.card;
    final number = card.ambulance;
    return ListView(
      padding: const EdgeInsets.all(ZadSpacing.lg),
      children: <Widget>[
        if (result.fromCache)
          Padding(
            padding: const EdgeInsets.only(bottom: ZadSpacing.md),
            child: Text(
              l.emergencyCardOffline(_when(context, card.generatedAt)),
              key: const Key('emergency-offline'),
              style: t.bodyLarge,
            ),
          ),
        FilledButton.icon(
          key: const Key('emergency-ambulance'),
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(64),
            backgroundColor: ZadColors.terracottaRust,
            textStyle: t.titleLarge,
          ),
          onPressed: number == null ? null : () => unawaited(onCall(number)),
          icon: const Icon(Icons.call),
          label: Text(
            number == null
                ? l.emergencyCardAmbulanceNone
                : l.emergencyCardAmbulance(number),
          ),
        ),
        for (final p in card.people) ...<Widget>[
          const SizedBox(height: ZadSpacing.xl),
          Text(p.isMe ? l.emergencyCardMe : p.person, style: t.headlineMedium),
          if (p.isEmpty)
            Text(l.emergencyCardNothing, style: t.bodyLarge)
          else ...<Widget>[
            if (p.conditions.isNotEmpty) ...<Widget>[
              const SizedBox(height: ZadSpacing.sm),
              Text(l.emergencyCardConditions, style: t.titleMedium),
              for (final c in p.conditions)
                Text(
                  c.note == null
                      ? _condition(l, c.condition)
                      : '${_condition(l, c.condition)}: ${c.note}',
                  style: t.titleLarge,
                ),
            ],
            if (p.medicines.isNotEmpty) ...<Widget>[
              const SizedBox(height: ZadSpacing.sm),
              Text(l.emergencyCardMedicines, style: t.titleMedium),
              for (final m in p.medicines)
                Text(
                  <String>[m.name, ?m.dosage, ?m.doseTimes].join(' · '),
                  style: t.titleLarge,
                ),
            ],
            for (final n in p.phones)
              Padding(
                padding: const EdgeInsets.only(top: ZadSpacing.sm),
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                  ),
                  onPressed: () => unawaited(onCall(n.number)),
                  icon: const Icon(Icons.call),
                  label: Text(
                    n.label == 'doctor'
                        ? l.emergencyCardPhoneDoctor
                        : l.emergencyCardPhoneEmergency,
                  ),
                ),
              ),
          ],
        ],
      ],
    );
  }
}
