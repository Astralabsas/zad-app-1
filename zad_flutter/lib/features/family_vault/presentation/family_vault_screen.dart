/// «خزنة العيلة» (8.9): setup with a recovery code shown once, joining with
/// that code, and the open vault. Closed to children and kids mode.
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/family_vault/application/family_vault_controller.dart';

/// Opens the vault.
Future<void> showFamilyVaultScreen(BuildContext context) =>
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const FamilyVaultScreen()),
    );

/// Asks for a title and saves [body] as an item, when the customer chooses.
/// Needs the vault to be open already; it says so when it is not.
Future<void> saveToFamilyVault(
  BuildContext context, {
  required String title,
  required String body,
  required bool emergency,
}) async {
  final container = ProviderScope.containerOf(context);
  final l = context.l10n;
  final messenger = ScaffoldMessenger.of(context);
  final controller = container.read(familyVaultControllerProvider.notifier);
  // The provider is autoDispose: hold it open while it loads.
  final sub = container.listen(familyVaultControllerProvider, (_, _) {});
  try {
    for (var i = 0; i < 100; i++) {
      if (sub.read().stage != VaultStage.loading) break;
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    if (sub.read().stage != VaultStage.open) {
      messenger.showSnackBar(SnackBar(content: Text(l.vaultNeedsOpen)));
      return;
    }
    final ok = await controller.save(
      VaultItem(
        id: controller.newId(),
        title: title,
        body: body,
        emergency: emergency,
      ),
    );
    messenger.showSnackBar(
      SnackBar(content: Text(ok ? l.vaultSaved : l.vaultSaveFailed)),
    );
  } finally {
    sub.close();
  }
}

/// The screen.
class FamilyVaultScreen extends ConsumerWidget {
  /// Creates it.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final state = ref.watch(familyVaultControllerProvider);
    final c = ref.read(familyVaultControllerProvider.notifier);
    return Scaffold(
      backgroundColor: ZadColors.canvasMid,
      appBar: AppBar(title: Text(l.vaultTitle)),
      // A child gets a bare screen: not even the vault's words.
      body: SafeArea(
        child: switch (state.stage) {
          VaultStage.closed => const SizedBox.shrink(),
          VaultStage.loading => const Center(
            child: CircularProgressIndicator(),
          ),
          VaultStage.failed => _Page(
            children: <Widget>[
              Text(l.vaultFailed, textAlign: TextAlign.center),
              const SizedBox(height: ZadSpacing.lg),
              FilledButton(
                onPressed: () => unawaited(c.load()),
                child: Text(l.vaultRetry),
              ),
            ],
          ),
          VaultStage.setup => _Page(
            children: <Widget>[
              Text(
                l.vaultSetupTitle,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: ZadSpacing.md),
              Text(l.vaultSetupBody),
              const SizedBox(height: ZadSpacing.md),
              Text(
                l.vaultLossWarning,
                key: const Key('vault-loss-warning'),
                style: TextStyle(color: ZadColors.terracottaRust),
              ),
              const SizedBox(height: ZadSpacing.lg),
              FilledButton(
                key: const Key('vault-create'),
                onPressed: () => unawaited(_create(context, c)),
                child: Text(l.vaultCreate),
              ),
            ],
          ),
          VaultStage.showCode => _CodePage(code: state.code ?? '', c: c),
          VaultStage.join => _JoinPage(c: c),
          VaultStage.open => _Open(state: state, c: c),
        },
      ),
    );
  }

  Future<void> _create(BuildContext context, FamilyVaultController c) async {
    final l = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    if (!await c.create()) {
      messenger.showSnackBar(SnackBar(content: Text(l.vaultFailed)));
    }
  }
}

class _Page extends StatelessWidget {
  const new({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(ZadSpacing.gutter),
    children: children,
  );
}

class _CodePage extends StatefulWidget {
  const new({required this.code, required this.c});

  final String code;
  final FamilyVaultController c;

  @override
  State<_CodePage> createState() => _CodePageState();
}

class _CodePageState extends State<_CodePage> {
  bool _saved = false;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return _Page(
      children: <Widget>[
        Text(l.vaultCodeTitle, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: ZadSpacing.md),
        Text(l.vaultCodeBody),
        const SizedBox(height: ZadSpacing.lg),
        Directionality(
          textDirection: TextDirection.ltr,
          child: SelectableText(
            widget.code,
            key: const Key('vault-code'),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
        ),
        const SizedBox(height: ZadSpacing.md),
        Text(
          l.vaultLossWarning,
          style: TextStyle(color: ZadColors.terracottaRust),
        ),
        CheckboxListTile(
          key: const Key('vault-code-saved'),
          value: _saved,
          onChanged: (v) => setState(() => _saved = v ?? false),
          title: Text(l.vaultCodeSaved),
        ),
        FilledButton(
          key: const Key('vault-continue'),
          onPressed: _saved ? () => unawaited(widget.c.confirmCode()) : null,
          child: Text(l.vaultContinue),
        ),
      ],
    );
  }
}

class _JoinPage extends StatefulWidget {
  const new({required this.c});

  final FamilyVaultController c;

  @override
  State<_JoinPage> createState() => _JoinPageState();
}

class _JoinPageState extends State<_JoinPage> {
  final TextEditingController _text = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _join() async {
    final l = context.l10n;
    setState(() {
      _busy = true;
      _error = null;
    });
    final r = await widget.c.join(_text.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = switch (r) {
        JoinResult.ok => null,
        JoinResult.wrongCode => l.vaultWrongCode,
        JoinResult.failed => l.vaultJoinFailed,
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return _Page(
      children: <Widget>[
        Text(l.vaultJoinTitle, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: ZadSpacing.md),
        Text(l.vaultJoinBody),
        const SizedBox(height: ZadSpacing.md),
        Text(
          l.vaultLossWarning,
          style: TextStyle(color: ZadColors.terracottaRust),
        ),
        const SizedBox(height: ZadSpacing.lg),
        TextField(
          key: const Key('vault-join-code'),
          controller: _text,
          textCapitalization: TextCapitalization.characters,
          autocorrect: false,
          enableSuggestions: false,
          decoration: InputDecoration(
            labelText: l.vaultCodeLabel,
            errorText: _error,
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: ZadSpacing.md),
        FilledButton(
          key: const Key('vault-join'),
          onPressed: _busy ? null : () => unawaited(_join()),
          child: Text(l.vaultOpen),
        ),
      ],
    );
  }
}

class _Open extends StatelessWidget {
  const new({required this.state, required this.c});

  final VaultState state;
  final FamilyVaultController c;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return ListView(
      padding: const EdgeInsets.all(ZadSpacing.gutter),
      children: <Widget>[
        if (state.offline)
          Padding(
            padding: const EdgeInsets.only(bottom: ZadSpacing.md),
            child: Text(l.vaultOfflineNote, key: const Key('vault-offline')),
          ),
        Text(l.vaultLossWarning),
        const SizedBox(height: ZadSpacing.md),
        if (state.items.isEmpty) Text(l.vaultEmpty),
        for (final item in state.items)
          Card(
            child: ListTile(
              leading: Icon(
                item.emergency ? Icons.medical_services : Icons.description,
              ),
              title: Text(item.title),
              subtitle: Text(item.body, maxLines: 3),
              onTap: () => unawaited(_edit(context, item)),
            ),
          ),
        const SizedBox(height: ZadSpacing.md),
        FilledButton.icon(
          key: const Key('vault-add'),
          onPressed: () => unawaited(_edit(context, null)),
          icon: const Icon(Icons.add),
          label: Text(l.vaultAdd),
        ),
        TextButton(
          onPressed: () => unawaited(c.newCode()),
          child: Text('${l.vaultNewCode} (${l.vaultNewCodeNote})'),
        ),
      ],
    );
  }

  Future<void> _edit(BuildContext context, VaultItem? item) async {
    final l = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final result = await showDialog<_Edit>(
      context: context,
      builder: (_) => _EditDialog(item: item),
    );
    if (result == null) return;
    final ok = result.delete
        ? await c.remove(item!.id)
        : await c.save(
            VaultItem(
              id: item?.id ?? c.newId(),
              title: result.title,
              body: result.body,
              emergency: result.emergency,
              image: result.image,
            ),
          );
    if (!ok) messenger.showSnackBar(SnackBar(content: Text(l.vaultSaveFailed)));
  }
}

class _Edit {
  const new({
    this.delete = false,
    this.title = '',
    this.body = '',
    this.emergency = false,
    this.image,
  });

  final bool delete;
  final String title;
  final String body;
  final bool emergency;
  final Uint8List? image;
}

class _EditDialog extends StatefulWidget {
  const new({required this.item});

  final VaultItem? item;

  @override
  State<_EditDialog> createState() => _EditDialogState();
}

class _EditDialogState extends State<_EditDialog> {
  late final TextEditingController _title = TextEditingController(
    text: widget.item?.title,
  );
  late final TextEditingController _body = TextEditingController(
    text: widget.item?.body,
  );
  late bool _emergency = widget.item?.emergency ?? false;
  late Uint8List? _image = widget.item?.image;
  bool _tooBig = false;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1024,
      maxHeight: 1024,
      imageQuality: 70,
    );
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    setState(() {
      _tooBig = bytes.length > kVaultImageMaxBytes;
      if (!_tooBig) _image = bytes;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return AlertDialog(
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            TextField(
              controller: _title,
              maxLength: 80,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(labelText: l.vaultItemTitle),
            ),
            TextField(
              controller: _body,
              maxLines: 6,
              maxLength: 4000,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(labelText: l.vaultItemBody),
            ),
            SwitchListTile(
              value: _emergency,
              onChanged: (v) => setState(() => _emergency = v),
              title: Text(l.vaultItemEmergency),
            ),
            if (_image != null) Image.memory(_image!, height: 120),
            OutlinedButton.icon(
              onPressed: () => unawaited(_pick()),
              icon: const Icon(Icons.photo),
              label: Text(l.vaultAddPhoto),
            ),
            if (_tooBig)
              Text(
                l.vaultPhotoTooBig,
                style: TextStyle(color: ZadColors.terracottaRust),
              ),
          ],
        ),
      ),
      actions: <Widget>[
        if (widget.item != null)
          TextButton(
            onPressed: () =>
                Navigator.of(context).pop(const _Edit(delete: true)),
            child: Text(l.vaultDelete),
          ),
        FilledButton(
          onPressed: _title.text.trim().isEmpty && _body.text.trim().isEmpty
              ? null
              : () => Navigator.of(context).pop(
                  _Edit(
                    title: _title.text.trim(),
                    body: _body.text,
                    emergency: _emergency,
                    image: _image,
                  ),
                ),
          child: Text(l.vaultSave),
        ),
      ],
    );
  }
}
