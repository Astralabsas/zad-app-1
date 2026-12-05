/// «Who is home»: the family's sharing adults, this adult's own switch and
/// quick buttons, and the family head's «save the home Wi-Fi». Nothing for a
/// child (the server answers «not eligible») or when the read fails.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/nearby/data/location_source.dart';
import 'package:zad/shared/presence/application/presence_controller.dart';
import 'package:zad/shared/presence/data/presence_remote.dart';
import 'package:zad/shared/presence/domain/presence.dart';

/// The card.
class FamilyPresenceCard extends ConsumerStatefulWidget {
  /// Creates it.
  const new({super.key});

  @override
  ConsumerState<FamilyPresenceCard> createState() => _CardState();
}

class _CardState extends ConsumerState<FamilyPresenceCard> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action) async {
    final failed = context.l10n.presenceFailed;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await action();
    } on Object catch (e) {
      debugPrint('presence action failed: $e');
      messenger.showSnackBar(SnackBar(content: Text(failed)));
    }
    if (!mounted) return;
    setState(() => _busy = false);
    ref.invalidate(presenceViewProvider);
  }

  /// Why location is asked, before Android asks.
  Future<bool> _allowLocation() async {
    final location = ref.read(locationSourceProvider);
    if (await location.access() == LocationAccess.granted) return true;
    if (!mounted) return false;
    final l = context.l10n;
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        scrollable: true,
        content: Text(l.presenceLocationWhy),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(c).pop(false),
            child: Text(l.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(c).pop(true),
            child: Text(l.presenceContinue),
          ),
        ],
      ),
    );
    if (yes != true) return false;
    return await location.request() == LocationAccess.granted;
  }

  Future<void> _share(bool on) => _run(() async {
    // Sharing works by hand even when location is refused.
    if (on) await _allowLocation();
    await ref.read(presenceRemoteProvider).share(on: on);
    if (!on) await ref.read(presenceHostProvider)?.watch(on: false);
  });

  Future<void> _put(Whereabouts state) =>
      _run(() => ref.read(presenceRemoteProvider).set(state, 'manual'));

  Future<void> _saveWifi() async {
    final l = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    await _run(() async {
      if (!await _allowLocation()) return;
      final bssid = (await ref.read(presenceHostProvider)?.wifi())?.bssid;
      if (bssid == null) {
        messenger.showSnackBar(SnackBar(content: Text(l.presenceNoWifi)));
        return;
      }
      final salt = newWifiSalt();
      await ref
          .read(presenceRemoteProvider)
          .saveWifi(salt: salt, hash: wifiHash(salt, bssid));
      messenger.showSnackBar(SnackBar(content: Text(l.presenceWifiSaved)));
    });
  }

  @override
  Widget build(BuildContext context) {
    final view = ref.watch(presenceViewProvider).value;
    if (view == null || !view.eligible) return const SizedBox.shrink();
    final l = context.l10n;
    String stateOf(HomeMember m) => switch (m.state) {
      Whereabouts.home when m.sleeping => l.presenceAsleep,
      Whereabouts.home => l.presenceHome,
      Whereabouts.away => l.presenceAway,
      Whereabouts.unknown => l.presenceUnknown,
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        ZadSpacing.gutter,
        ZadSpacing.sm,
        ZadSpacing.gutter,
        0,
      ),
      child: Material(
        color: ZadColors.surface,
        borderRadius: BorderRadius.circular(ZadRadii.card),
        child: Padding(
          padding: const EdgeInsets.all(ZadSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(l.presenceTitle, style: ZadType.titleMedium),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l.presenceShare, style: ZadType.bodyMedium),
                subtitle: Text(
                  l.presenceShareNote,
                  style: ZadType.labelSmall.copyWith(color: ZadColors.inkMuted),
                ),
                value: view.share,
                onChanged: _busy ? null : _share,
              ),
              if (view.share)
                Wrap(
                  spacing: ZadSpacing.sm,
                  children: <Widget>[
                    for (final (state, label) in <(Whereabouts, String)>[
                      (Whereabouts.home, l.presenceHome),
                      (Whereabouts.away, l.presenceAway),
                    ])
                      ChoiceChip(
                        label: Text(label),
                        selected: view.state == state,
                        onSelected: _busy ? null : (_) => _put(state),
                      ),
                  ],
                ),
              for (final m in view.members)
                Padding(
                  padding: const EdgeInsets.only(top: ZadSpacing.sm),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          m.name ?? l.presenceSomeone,
                          style: ZadType.bodyMedium,
                        ),
                      ),
                      Text(
                        stateOf(m),
                        style: ZadType.labelMedium.copyWith(
                          color: ZadColors.inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              if (view.isHead)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    onPressed: _busy ? null : _saveWifi,
                    icon: const Icon(Icons.wifi),
                    label: Text(
                      view.wifi == null
                          ? l.presenceSaveWifi
                          : l.presenceUpdateWifi,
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
