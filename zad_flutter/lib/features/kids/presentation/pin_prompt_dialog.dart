/// Kotlin's `PinPromptDialog`: the one PIN for entering and leaving kids
/// mode. The first use sets it (typed twice), after that it is checked, and a
/// wrong guess locks the field for a moment.
///
/// Except on a child's own account: there the first use would let the child
/// choose the PIN and unlock full mode themselves (Kotlin's hole too), so a
/// child with no PIN on the phone is told to ask a parent instead.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/components/zad_hero_dialog.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/worlds/art/zad_art.dart';
import 'package:zad/shared/worlds/art/zad_art_kinds.dart';

/// Asks for the PIN; true once it is set or verified.
Future<bool> showPinPrompt(BuildContext context) async =>
    await showDialog<bool>(
      context: context,
      builder: (_) => const PinPromptDialog(),
    ) ??
    false;

enum _Stage { verify, setupEnter, setupConfirm, askParent }

/// The PIN dialog.
class PinPromptDialog extends ConsumerStatefulWidget {
  /// Creates the dialog.
  const new({super.key});

  @override
  ConsumerState<PinPromptDialog> createState() => _PinPromptDialogState();
}

class _PinPromptDialogState extends ConsumerState<PinPromptDialog> {
  late _Stage _stage = ref.read(kidsModeProvider.notifier).hasPin
      ? _Stage.verify
      : ref.read(isChildRoleProvider)
      ? _Stage.askParent
      : _Stage.setupEnter;
  final TextEditingController _pin = TextEditingController();
  String _first = '';
  String? _error;
  Timer? _poll;
  Duration _lock = Duration.zero;

  @override
  void initState() {
    super.initState();
    // Polls the controller-level delay, as Kotlin does, so guessing stays
    // throttled however often the dialog is reopened.
    _poll = Timer.periodic(const Duration(milliseconds: 100), (_) {
      final left = ref.read(kidsModeProvider.notifier).backoffRemaining;
      if (left != _lock && mounted) setState(() => _lock = left);
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    _pin.dispose();
    super.dispose();
  }

  void _submit() {
    if (_lock > Duration.zero) return;
    final pin = _pin.text;
    if (pin.length < 4) {
      setState(() => _error = context.l10n.kidsPinMinDigits);
      return;
    }
    final kids = ref.read(kidsModeProvider.notifier);
    switch (_stage) {
      case _Stage.verify:
        if (kids.verify(pin)) {
          Navigator.of(context).pop(true);
        } else {
          _pin.clear();
          setState(() {
            _error = context.l10n.kidsPinWrong;
            _lock = kids.backoffRemaining;
          });
        }
      case _Stage.setupEnter:
        _first = pin;
        _pin.clear();
        setState(() {
          _error = null;
          _stage = _Stage.setupConfirm;
        });
      case _Stage.askParent:
        return;
      case _Stage.setupConfirm:
        if (pin == _first) {
          kids.setPin(pin);
          Navigator.of(context).pop(true);
        } else {
          _pin.clear();
          _first = '';
          setState(() {
            _error = context.l10n.kidsPinMismatch;
            _stage = _Stage.setupEnter;
          });
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_stage == _Stage.askParent) {
      return ZadHeroDialog(
        art: ZadArt.icon(ZadIconArt.family, size: 64),
        scrollable: true,
        title: Text(context.l10n.drawerKidsMode),
        content: Text(
          context.l10n.kidsExitNeedsParent,
          style: TextStyle(color: ZadColors.inkMuted),
        ),
        actions: <Widget>[
          FilledButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(context.l10n.commonOk),
          ),
        ],
      );
    }
    final locked = _lock > Duration.zero;
    return ZadHeroDialog(
      art: ZadArt.icon(ZadIconArt.shield, size: 64),
      scrollable: true,
      title: Text(switch (_stage) {
        _Stage.verify => context.l10n.kidsPinVerifyTitle,
        _Stage.setupEnter => context.l10n.kidsPinSetupTitle,
        _Stage.setupConfirm => context.l10n.kidsPinConfirmTitle,
        _Stage.askParent => context.l10n.drawerKidsMode,
      }),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (_stage != _Stage.verify) ...<Widget>[
            Text(
              context.l10n.kidsPinNeededEachTime,
              style: TextStyle(color: ZadColors.inkMuted),
            ),
            const SizedBox(height: 8),
          ],
          TextField(
            controller: _pin,
            autofocus: true,
            enabled: !locked,
            obscureText: true,
            keyboardType: TextInputType.number,
            inputFormatters: <TextInputFormatter>[
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(6),
            ],
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
            onSubmitted: (_) => _submit(),
            decoration: const InputDecoration(
              labelText: 'PIN',
              border: OutlineInputBorder(),
            ),
          ),
          if (_error != null) ...<Widget>[
            const SizedBox(height: 4),
            Text(_error!, style: TextStyle(color: ZadColors.terracottaRust)),
          ],
          if (locked) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              context.l10n.kidsWaitAndRetry,
              style: TextStyle(color: ZadColors.inkMuted),
            ),
          ],
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(context.l10n.commonCancel),
        ),
        FilledButton(
          onPressed: locked ? null : _submit,
          child: Text(context.l10n.commonConfirm),
        ),
      ],
    );
  }
}
