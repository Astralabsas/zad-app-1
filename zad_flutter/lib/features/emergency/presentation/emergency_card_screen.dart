/// «كارت الطوارئ»: big type, one tap to call, and it still opens with no
/// signal (the saved copy). Read-only; nothing here is a diagnosis.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:zad/core/data/local/screen_cache.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/emergency/data/emergency_card_repository.dart';
import 'package:zad/shared/biometric/biometric_gate.dart';
import 'package:zad/shared/family_vault/application/family_vault_controller.dart';
import 'package:zad/shared/navigation/zad_screens.dart';

/// Opens the card.
Future<void> showEmergencyCard(BuildContext context) => Navigator.of(context)
    .push<void>(
      MaterialPageRoute<void>(builder: (_) => const EmergencyCardScreen()),
    );

/// The screen. With the person's own fingerprint/face lock on, it asks first;
/// cancel keeps it shut, and any failure of the phone opens it (never lock
/// someone out of their own emergency info).
class EmergencyCardScreen extends ConsumerStatefulWidget {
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
  ConsumerState<EmergencyCardScreen> createState() => _ScreenState();
}

class _ScreenState extends ConsumerState<EmergencyCardScreen> {
  bool _checking = true;
  bool _locked = false;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    unawaited(_unlock());
  }

  Future<void> _unlock() async {
    final reason = context.l10n.emergencyBiometricReason;
    final on = emergencyBiometricOn(
      ref.read(screenCacheProvider),
      ref.read(emergencyUserIdProvider),
    );
    var locked = false;
    if (on) {
      final outcome = await ref
          .read(biometricGateProvider)
          .authenticate(reason);
      locked = outcome == BiometricOutcome.cancelled;
    }
    if (!mounted) return;
    setState(() {
      _checking = false;
      _locked = locked;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final onCall = widget.onCall;
    final Widget body;
    if (_checking) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_locked) {
      body = Center(
        child: FilledButton.icon(
          key: const Key('emergency-unlock'),
          onPressed: () {
            setState(() {
              _checking = true;
              _locked = false;
            });
            unawaited(_unlock());
          },
          icon: const Icon(Icons.lock_open),
          label: Text(l.emergencyBiometricUnlock),
        ),
      );
    } else {
      body = ref
          .watch(emergencyCardProvider)
          .when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) => _Unavailable(onCall: onCall),
            data: (r) => r == null
                ? _Unavailable(onCall: onCall)
                : _CardBody(result: r, onCall: onCall),
          );
    }
    return Scaffold(
      appBar: AppBar(title: Text(l.emergencyCardTitle)),
      body: body,
    );
  }
}

/// «اقفل الكارت بالبصمة أو الوش»: shown only when the phone has one enrolled.
/// Turning it on takes one pass first; it is this person's own choice.
class _BiometricToggle extends ConsumerStatefulWidget {
  const new();

  @override
  ConsumerState<_BiometricToggle> createState() => _ToggleState();
}

class _ToggleState extends ConsumerState<_BiometricToggle> {
  bool _available = false;
  bool _on = false;

  @override
  void initState() {
    super.initState();
    _on = emergencyBiometricOn(
      ref.read(screenCacheProvider),
      ref.read(emergencyUserIdProvider),
    );
    unawaited(
      ref.read(biometricGateProvider).isAvailable().then((v) {
        if (mounted) setState(() => _available = v);
      }),
    );
  }

  Future<void> _set(bool on) async {
    final cache = ref.read(screenCacheProvider);
    final userId = ref.read(emergencyUserIdProvider);
    if (on) {
      final outcome = await ref
          .read(biometricGateProvider)
          .authenticate(context.l10n.emergencyBiometricReason);
      if (outcome != BiometricOutcome.passed) return;
    }
    await setEmergencyBiometric(cache, userId, on: on);
    if (mounted) setState(() => _on = on);
  }

  @override
  Widget build(BuildContext context) {
    if (!_available && !_on) return const SizedBox.shrink();
    final l = context.l10n;
    return Padding(
      padding: const EdgeInsets.only(top: ZadSpacing.xl),
      child: SwitchListTile(
        key: const Key('emergency-biometric-toggle'),
        value: _on,
        onChanged: (v) => unawaited(_set(v)),
        title: Text(l.emergencyBiometricTitle),
        subtitle: Text(l.emergencyBiometricNote),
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

class _CardBody extends ConsumerWidget {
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

  // A plain-text copy of the card, for the family vault.
  String _text(ZadL10n l) => <String>[
    for (final p in result.card.people)
      <String>[
        if (p.isMe) l.emergencyCardMe else p.person,
        for (final c in p.conditions)
          if (c.note == null)
            _condition(l, c.condition)
          else
            '${_condition(l, c.condition)}: ${c.note}',
        for (final m in p.medicines)
          <String>[m.name, ?m.dosage, ?m.doseTimes].join(' · '),
        for (final n in p.phones) n.number,
      ].join('\n'),
  ].join('\n\n');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
        // Only when the person chooses: nothing is moved or copied by itself.
        if (ref.watch(familyVaultAvailableProvider).value ?? false)
          Padding(
            padding: const EdgeInsets.only(top: ZadSpacing.xl),
            child: OutlinedButton.icon(
              key: const Key('emergency-save-to-vault'),
              onPressed: () => unawaited(
                ZadScreens.saveToFamilyVault(
                  context,
                  title: l.vaultEmergencyKind,
                  body: _text(l),
                  emergency: true,
                ),
              ),
              icon: const Icon(Icons.lock),
              label: Text(l.vaultSaveCopy),
            ),
          ),
        const _BiometricToggle(),
      ],
    );
  }
}
