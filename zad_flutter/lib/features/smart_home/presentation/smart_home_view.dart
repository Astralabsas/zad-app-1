/// «الأجهزة»: the household's smart-home section, over the user's own
/// Home Assistant.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/components/zad_card.dart';
import 'package:zad/core/design/components/zad_empty_state.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/smart_home/application/smart_home_controller.dart';
import 'package:zad/features/smart_home/domain/ha_device.dart';
import 'package:zad/features/smart_home/presentation/smart_home_scene.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/worlds/world_scene.dart';

/// The section. A child account, or a phone in kids mode, gets nothing: the
/// controller is not even built, so no keystore read and no network call.
class SmartHomeView extends ConsumerWidget {
  /// Creates the view.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(privateSpaceAllowedProvider)) return const SizedBox.shrink();
    final l = context.l10n;
    final s = ref.watch(smartHomeControllerProvider);
    final c = ref.read(smartHomeControllerProvider.notifier);
    switch (s.phase) {
      case HaPhase.checking:
        return const Center(child: CircularProgressIndicator());
      case HaPhase.connecting when s.devices.isEmpty:
        return Center(
          child: Semantics(
            label: l.smartHomeConnecting,
            child: const CircularProgressIndicator(),
          ),
        );
      case HaPhase.notConnected:
        return _ConnectForm(error: s.formError);
      case HaPhase.wrongToken:
        return _Problem(
          message: l.smartHomeErrToken,
          action: l.smartHomeDisconnect,
          onAction: c.disconnect,
        );
      case HaPhase.unreachable:
        return _Problem(
          message: l.smartHomeErrUnreachable,
          action: l.smartHomeRetry,
          onAction: c.refresh,
          second: l.smartHomeDisconnect,
          onSecond: c.disconnect,
        );
      case HaPhase.connecting:
      case HaPhase.ready:
        if (s.devices.isEmpty) {
          return ListView(
            padding: const EdgeInsets.all(ZadSpacing.md),
            children: <Widget>[
              const WorldSceneCanvas(scene: SmartHomeScene.new),
              ZadEmptyState(
                icon: Icons.home_outlined,
                title: l.smartHomeEmptyTitle,
                message: l.smartHomeEmptyBody,
                action: TextButton(
                  onPressed: c.disconnect,
                  child: Text(l.smartHomeDisconnect),
                ),
              ),
            ],
          );
        }
        return _DeviceList(state: s);
    }
  }
}

class _Problem extends StatelessWidget {
  const new({
    required this.message,
    required this.action,
    required this.onAction,
    this.second,
    this.onSecond,
  });

  final String message;
  final String action;
  final VoidCallback onAction;
  final String? second;
  final VoidCallback? onSecond;

  @override
  Widget build(BuildContext context) => ZadEmptyState(
    icon: Icons.wifi_off_rounded,
    title: context.l10n.smartHomeTitle,
    message: message,
    action: Wrap(
      spacing: ZadSpacing.sm,
      children: <Widget>[
        FilledButton(
          onPressed: onAction,
          style: FilledButton.styleFrom(minimumSize: const Size(44, 44)),
          child: Text(action),
        ),
        if (second != null)
          TextButton(
            onPressed: onSecond,
            style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
            child: Text(second!),
          ),
      ],
    ),
  );
}

class _ConnectForm extends ConsumerStatefulWidget {
  const new({this.error});

  final HaFormError? error;

  @override
  ConsumerState<_ConnectForm> createState() => _ConnectFormState();
}

class _ConnectFormState extends ConsumerState<_ConnectForm> {
  final TextEditingController _address = TextEditingController();
  final TextEditingController _token = TextEditingController();

  @override
  void dispose() {
    _address.dispose();
    _token.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final error = switch (widget.error) {
      HaFormError.address => l.smartHomeErrAddress,
      HaFormError.token => l.smartHomeErrToken,
      HaFormError.unreachable => l.smartHomeErrUnreachable,
      null => null,
    };
    return ListView(
      padding: const EdgeInsets.all(ZadSpacing.md).copyWith(
        bottom: ZadSpacing.md + MediaQuery.paddingOf(context).bottom,
      ),
      children: <Widget>[
        const WorldSceneCanvas(scene: SmartHomeScene.new),
        const SizedBox(height: ZadSpacing.md),
        Text(l.smartHomeTitle, style: ZadType.titleLarge),
        const SizedBox(height: ZadSpacing.sm),
        Text(l.smartHomeIntro, style: ZadType.bodyMedium),
        const SizedBox(height: ZadSpacing.md),
        TextField(
          controller: _address,
          keyboardType: TextInputType.url,
          autocorrect: false,
          textDirection: TextDirection.ltr,
          decoration: InputDecoration(
            labelText: l.smartHomeAddressLabel,
            hintText: l.smartHomeAddressHint,
          ),
        ),
        const SizedBox(height: ZadSpacing.sm),
        TextField(
          controller: _token,
          obscureText: true,
          autocorrect: false,
          enableSuggestions: false,
          textDirection: TextDirection.ltr,
          decoration: InputDecoration(labelText: l.smartHomeTokenLabel),
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: ZadSpacing.sm),
            child: Semantics(
              liveRegion: true,
              child: Text(
                error,
                style: ZadType.bodyMedium.copyWith(
                  color: ZadColors.terracottaRust,
                ),
              ),
            ),
          ),
        const SizedBox(height: ZadSpacing.md),
        FilledButton(
          onPressed: () => ref
              .read(smartHomeControllerProvider.notifier)
              .connect(_address.text, _token.text),
          style: FilledButton.styleFrom(minimumSize: const Size(44, 48)),
          child: Text(l.smartHomeConnect),
        ),
      ],
    );
  }
}

class _DeviceList extends ConsumerWidget {
  const new({required this.state});

  final HaState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    String kindLabel(HaKind k) => switch (k) {
      HaKind.light => l.smartHomeKindLight,
      HaKind.switch_ => l.smartHomeKindSwitch,
      HaKind.fan => l.smartHomeKindFan,
      HaKind.climate => l.smartHomeKindClimate,
      HaKind.cover => l.smartHomeKindCover,
      HaKind.lock => l.smartHomeKindLock,
    };
    return RefreshIndicator(
      onRefresh: ref.read(smartHomeControllerProvider.notifier).refresh,
      child: ListView(
        padding: const EdgeInsets.all(ZadSpacing.md).copyWith(
          bottom: ZadSpacing.md + MediaQuery.paddingOf(context).bottom,
        ),
        children: <Widget>[
          const WorldSceneCanvas(scene: SmartHomeScene.new),
          const SizedBox(height: ZadSpacing.md),
          if (state.notConfirmed != null)
            Padding(
              padding: const EdgeInsets.only(bottom: ZadSpacing.sm),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  l.smartHomeNotConfirmed(state.notConfirmed!),
                  style: ZadType.bodyMedium.copyWith(
                    color: ZadColors.terracottaRust,
                  ),
                ),
              ),
            ),
          for (final kind in HaKind.values)
            if (state.devices.any((d) => d.kind == kind)) ...<Widget>[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: ZadSpacing.xs),
                child: Semantics(
                  header: true,
                  child: Text(kindLabel(kind), style: ZadType.titleMedium),
                ),
              ),
              for (final d in state.devices.where((d) => d.kind == kind))
                Padding(
                  padding: const EdgeInsets.only(bottom: ZadSpacing.xs),
                  child: _DeviceRow(device: d, busy: state.busy.contains(d.id)),
                ),
            ],
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              onPressed: ref
                  .read(smartHomeControllerProvider.notifier)
                  .disconnect,
              style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
              child: Text(l.smartHomeDisconnect),
            ),
          ),
        ],
      ),
    );
  }
}

class _DeviceRow extends ConsumerWidget {
  const new({required this.device, required this.busy});

  final HaDevice device;
  final bool busy;

  /// Asks first; true only on an explicit «تأكيد».
  Future<bool> _confirm(BuildContext context, String action) async {
    final l = context.l10n;
    return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            content: Text(l.smartHomeConfirmBody(action, device.name)),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: Text(l.commonCancel),
              ),
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: Text(l.commonConfirm),
              ),
            ],
          ),
        ) ??
        false;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final c = ref.read(smartHomeControllerProvider.notifier);
    final d = device;
    final off = busy || d.unavailable;
    String stateLabel() => d.unavailable
        ? l.smartHomeStateUnavailable
        : d.isOn
        ? l.smartHomeStateOn
        : l.smartHomeStateOff;

    Widget confirmed(String label, String service, String settled) =>
        FilledButton.tonal(
          onPressed: off
              ? null
              : () async {
                  if (await _confirm(context, label)) {
                    await c.act(d, service, settled);
                  }
                },
          style: FilledButton.styleFrom(minimumSize: const Size(44, 44)),
          child: Text(label),
        );

    final control = switch (d.kind) {
      HaKind.lock =>
        d.state == 'locked'
            ? confirmed(l.smartHomeUnlock, 'unlock', 'unlocked')
            : confirmed(l.smartHomeLock, 'lock', 'locked'),
      HaKind.cover => Wrap(
        children: <Widget>[
          confirmed(l.smartHomeOpen, 'open_cover', 'open'),
          const SizedBox(width: ZadSpacing.xs),
          confirmed(l.smartHomeClose, 'close_cover', 'closed'),
        ],
      ),
      HaKind.climate => Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (d.targetTemp case final t?) ...<Widget>[
            IconButton(
              tooltip: l.smartHomeTempDown,
              onPressed: off ? null : () => c.setTarget(d, t - d.tempStep),
              icon: const Icon(Icons.remove_rounded),
              style: IconButton.styleFrom(minimumSize: const Size(44, 44)),
            ),
            Text(l.smartHomeTarget(_fmt(t))),
            IconButton(
              tooltip: l.smartHomeTempUp,
              onPressed: off ? null : () => c.setTarget(d, t + d.tempStep),
              icon: const Icon(Icons.add_rounded),
              style: IconButton.styleFrom(minimumSize: const Size(44, 44)),
            ),
          ],
          _toggle(c, off),
        ],
      ),
      _ => _toggle(c, off),
    };

    return ZadCard(
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(d.name, style: ZadType.titleSmall),
                if (!(d.kind == HaKind.lock || d.kind == HaKind.cover) ||
                    d.unavailable)
                  Text(stateLabel(), style: ZadType.bodySmall),
              ],
            ),
          ),
          if (busy)
            const SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          else
            control,
        ],
      ),
    );
  }

  Widget _toggle(SmartHomeController c, bool off) => Semantics(
    label: device.name,
    child: Switch(
      value: device.isOn,
      onChanged: off ? null : (v) => c.setOn(device, on: v),
    ),
  );

  static String _fmt(double t) =>
      t == t.roundToDouble() ? t.toStringAsFixed(0) : t.toString();
}
