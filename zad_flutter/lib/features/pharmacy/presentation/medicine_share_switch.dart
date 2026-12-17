/// «شارك سعر الدوا مع الجيران»: off until the customer turns it on, and only
/// shown when the server says the account may share (never a child).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/pharmacy/data/medicine_scan_remote.dart';

/// The switch.
class MedicineShareSwitch extends ConsumerStatefulWidget {
  /// Creates it.
  const new({super.key});

  @override
  ConsumerState<MedicineShareSwitch> createState() => _ShareState();
}

class _ShareState extends ConsumerState<MedicineShareSwitch> {
  MedicineScanState? _state;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final s = await ref.read(medicineScanRemoteProvider).state();
      if (mounted) setState(() => _state = s);
    } on Object catch (e) {
      debugPrint('[medicine] share state not read: $e');
    }
  }

  Future<void> _set(bool on) async {
    if (_saving) return;
    final failed = context.l10n.msFailed;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _saving = true);
    try {
      final kept = await ref
          .read(medicineScanRemoteProvider)
          .setCrowdShare(on: on);
      final s = _state;
      if (mounted && s != null) {
        setState(
          () => _state = (allowed: true, consented: true, crowdShare: kept),
        );
      }
    } on Object catch (e) {
      debugPrint('[medicine] share not stored: $e');
      if (mounted) messenger.showSnackBar(SnackBar(content: Text(failed)));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _state;
    if (s == null || !s.allowed || !s.consented) return const SizedBox.shrink();
    final l = context.l10n;
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(l.msShareTitle),
      subtitle: Text(
        l.msShareBody,
        style: ZadType.labelSmall.copyWith(color: ZadColors.inkMuted),
      ),
      value: s.crowdShare,
      onChanged: _saving ? null : (v) => unawaited(_set(v)),
    );
  }
}
