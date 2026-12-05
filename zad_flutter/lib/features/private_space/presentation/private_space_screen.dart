/// «حاجتي أنا»: activation, restore, the PIN lock and the open space. Closed
/// to children and kids mode, and locked again when the app leaves the front.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/private_space/application/private_space_controller.dart';
import 'package:zad/features/private_space/data/private_cipher.dart';
import 'package:zad/features/private_space/domain/cycle_estimate.dart';
import 'package:zad/features/private_space/domain/private_entry.dart';
import 'package:zad/features/private_space/presentation/private_space_open.dart';
import 'package:zad/shared/alerts/application/local_reminders.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';

/// Opens the space.
Future<void> showPrivateSpaceScreen(BuildContext context) =>
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const PrivateSpaceScreen()),
    );

/// The screen.
class PrivateSpaceScreen extends ConsumerWidget {
  /// Creates it.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // For a child there is no such screen: not even its title.
    if (!ref.watch(privateSpaceAllowedProvider)) {
      return Scaffold(appBar: AppBar());
    }
    return const _Space();
  }
}

class _Space extends ConsumerStatefulWidget {
  const new();

  @override
  ConsumerState<_Space> createState() => _SpaceState();
}

class _SpaceState extends ConsumerState<_Space> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Only an open space locks: the activation screen has to survive a trip
    // to a password manager with the recovery key.
    _lifecycle = AppLifecycleListener(
      onHide: () {
        if (ref.read(privateSpaceControllerProvider).stage !=
            PrivateStage.open) {
          return;
        }
        final route = ModalRoute.of(context);
        Navigator.of(context).popUntil((r) => r == route);
        ref.read(privateSpaceControllerProvider.notifier).lock();
      },
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  // The reminder follows what the open space knows; a deleted space has none.
  void _syncReminder(PrivateSpaceState state, String text) {
    if (state.stage != PrivateStage.open && state.stage != PrivateStage.setup) {
      return;
    }
    final estimate = estimateCycle(<DateTime>[
      for (final e in state.of(PrivateKind.cycle)) ?e.day,
    ]);
    unawaited(
      ref
          .read(localRemindersProvider)
          .syncPrivateReminder(
            state.supplyReminder ? estimate?.supplyDay : null,
            text,
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    ref.listen(
      privateSpaceControllerProvider,
      (_, next) => _syncReminder(next, l.psReminderText),
    );
    final state = ref.watch(privateSpaceControllerProvider);
    final controller = ref.read(privateSpaceControllerProvider.notifier);
    if (state.stage == PrivateStage.open) return const PrivateSpaceOpen();
    return Scaffold(
      backgroundColor: ZadColors.canvasMid,
      appBar: AppBar(title: Text(l.psTitle)),
      body: SafeArea(
        child: switch (state.stage) {
          PrivateStage.loading => const Center(
            child: CircularProgressIndicator(),
          ),
          PrivateStage.failed => _Page(
            children: <Widget>[
              Text(l.psFailed, textAlign: TextAlign.center),
              const SizedBox(height: ZadSpacing.lg),
              FilledButton(
                onPressed: () => unawaited(controller.load()),
                child: Text(l.psRetry),
              ),
            ],
          ),
          PrivateStage.setup => const _Setup(),
          PrivateStage.restore => const _Restore(),
          PrivateStage.locked || PrivateStage.open => const _Locked(),
        },
      ),
    );
  }
}

class _Page extends StatelessWidget {
  const new({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(ZadSpacing.gutter),
    children: <Widget>[
      Text(
        context.l10n.psOnlyYou,
        style: ZadType.titleMedium,
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: ZadSpacing.lg),
      ...children,
    ],
  );
}

/// A PIN field.
class _PinField extends StatelessWidget {
  const new({
    required this.controller,
    required this.label,
    this.onChanged,
    super.key,
  });

  final TextEditingController controller;
  final String label;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    obscureText: true,
    maxLength: 8,
    keyboardType: TextInputType.number,
    inputFormatters: <TextInputFormatter>[
      FilteringTextInputFormatter.digitsOnly,
    ],
    enableSuggestions: false,
    autocorrect: false,
    enableIMEPersonalizedLearning: false,
    onChanged: onChanged,
    decoration: InputDecoration(labelText: label, counterText: ''),
  );
}

bool _pinOk(TextEditingController a, TextEditingController b) =>
    a.text.length >= 4 && a.text == b.text;

/// The recovery key with its copy button.
class RecoveryKeyBox extends StatelessWidget {
  /// Creates it.
  const new(this.recovery, {super.key});

  /// The key as text.
  final String recovery;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        SelectableText(
          recovery,
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.center,
          style: ZadType.titleMedium,
        ),
        const SizedBox(height: ZadSpacing.sm),
        OutlinedButton.icon(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: recovery));
            if (!context.mounted) return;
            ScaffoldMessenger.maybeOf(context)
                ?.showSnackBar(SnackBar(content: Text(l.psCopied)));
          },
          icon: const Icon(Icons.copy),
          label: Text(l.psCopy),
        ),
        const SizedBox(height: ZadSpacing.sm),
        Text(
          l.psRecoveryWarning,
          style: ZadType.bodyMedium.copyWith(color: ZadColors.terracottaRust),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

class _Setup extends ConsumerStatefulWidget {
  const new();

  @override
  ConsumerState<_Setup> createState() => _SetupState();
}

class _SetupState extends ConsumerState<_Setup> {
  final TextEditingController _pin = TextEditingController();
  final TextEditingController _again = TextEditingController();
  Uint8List? _key;
  bool _saved = false;
  bool _busy = false;

  @override
  void dispose() {
    _pin.dispose();
    _again.dispose();
    super.dispose();
  }

  Future<void> _activate(Uint8List key) async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final failed = context.l10n.psFailed;
    final ok = await ref
        .read(privateSpaceControllerProvider.notifier)
        .activate(key, _pin.text);
    if (ok) return;
    messenger?.showSnackBar(SnackBar(content: Text(failed)));
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final key = _key;
    if (key == null) {
      return _Page(
        children: <Widget>[
          Text(l.psIntro, textAlign: TextAlign.center),
          const SizedBox(height: ZadSpacing.sm),
          Text(l.psNotInBudget, textAlign: TextAlign.center),
          const SizedBox(height: ZadSpacing.lg),
          FilledButton(
            onPressed: () => setState(() => _key = newPrivateKey()),
            child: Text(l.psStart),
          ),
        ],
      );
    }
    return _Page(
      children: <Widget>[
        Text(l.psRecoveryTitle, style: ZadType.titleLarge),
        const SizedBox(height: ZadSpacing.sm),
        Text(l.psRecoveryExplain),
        const SizedBox(height: ZadSpacing.md),
        RecoveryKeyBox(recoveryKeyOf(key)),
        const SizedBox(height: ZadSpacing.md),
        CheckboxListTile(
          value: _saved,
          onChanged: (v) => setState(() => _saved = v ?? false),
          title: Text(l.psSavedConfirm),
        ),
        _PinField(
          key: const Key('psPin'),
          controller: _pin,
          label: l.psPin,
          onChanged: (_) => setState(() {}),
        ),
        _PinField(
          key: const Key('psPinAgain'),
          controller: _again,
          label: l.psPinAgain,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: ZadSpacing.md),
        FilledButton(
          onPressed: _saved && !_busy && _pinOk(_pin, _again)
              ? () => unawaited(_activate(key))
              : null,
          child: Text(l.psActivate),
        ),
      ],
    );
  }
}

class _Restore extends ConsumerStatefulWidget {
  const new();

  @override
  ConsumerState<_Restore> createState() => _RestoreState();
}

class _RestoreState extends ConsumerState<_Restore> {
  final TextEditingController _recovery = TextEditingController();
  final TextEditingController _pin = TextEditingController();
  final TextEditingController _again = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _recovery.dispose();
    _pin.dispose();
    _again.dispose();
    super.dispose();
  }

  Future<void> _restore() async {
    final l = context.l10n;
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await ref
        .read(privateSpaceControllerProvider.notifier)
        .restore(_recovery.text, _pin.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = switch (result) {
        RestoreResult.ok => null,
        RestoreResult.mistyped => l.psMistyped,
        RestoreResult.wrongKey => l.psWrongKey,
        RestoreResult.failed => l.psFailed,
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final error = _error;
    return _Page(
      children: <Widget>[
        Text(l.psRestoreExplain),
        const SizedBox(height: ZadSpacing.md),
        TextField(
          key: const Key('psRecovery'),
          controller: _recovery,
          textDirection: TextDirection.ltr,
          minLines: 2,
          maxLines: 3,
          enableSuggestions: false,
          autocorrect: false,
          enableIMEPersonalizedLearning: false,
          decoration: InputDecoration(labelText: l.psRecoveryTitle),
        ),
        _PinField(
          key: const Key('psPin'),
          controller: _pin,
          label: l.psPin,
          onChanged: (_) => setState(() {}),
        ),
        _PinField(
          key: const Key('psPinAgain'),
          controller: _again,
          label: l.psPinAgain,
          onChanged: (_) => setState(() {}),
        ),
        if (error != null)
          Text(
            error,
            style: ZadType.bodyMedium.copyWith(color: ZadColors.terracottaRust),
          ),
        const SizedBox(height: ZadSpacing.md),
        FilledButton(
          onPressed: !_busy && _pinOk(_pin, _again)
              ? () => unawaited(_restore())
              : null,
          child: Text(l.psRestore),
        ),
        const SizedBox(height: ZadSpacing.lg),
        TextButton(
          onPressed: () => unawaited(confirmWipeSpace(context, ref)),
          child: Text(l.psStartOver),
        ),
      ],
    );
  }
}

class _Locked extends ConsumerStatefulWidget {
  const new();

  @override
  ConsumerState<_Locked> createState() => _LockedState();
}

class _LockedState extends ConsumerState<_Locked> {
  final TextEditingController _pin = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  Future<void> _unlock() async {
    if (_busy || _pin.text.isEmpty) return;
    final l = context.l10n;
    final controller = ref.read(privateSpaceControllerProvider.notifier);
    setState(() => _busy = true);
    final ok = await controller.unlock(_pin.text);
    if (ok || !mounted) return;
    final wait = await controller.pinWait();
    if (!mounted) return;
    _pin.clear();
    setState(() {
      _busy = false;
      _error = wait.inSeconds > 2 ? l.psPinWait(wait.inSeconds) : l.psWrongPin;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final error = _error;
    return _Page(
      children: <Widget>[
        _PinField(key: const Key('psPin'), controller: _pin, label: l.psPin),
        if (error != null)
          Text(
            error,
            style: ZadType.bodyMedium.copyWith(color: ZadColors.terracottaRust),
          ),
        const SizedBox(height: ZadSpacing.md),
        FilledButton(
          onPressed: _busy ? null : () => unawaited(_unlock()),
          child: Text(l.psUnlock),
        ),
        TextButton(
          onPressed: ref
              .read(privateSpaceControllerProvider.notifier)
              .forgotPin,
          child: Text(l.psForgotPin),
        ),
      ],
    );
  }
}
