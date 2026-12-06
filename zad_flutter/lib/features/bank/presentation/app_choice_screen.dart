/// «زاد يقرا من إيه؟» (item 60): the banks and the SMS apps are read as
/// before; any other app only once the customer switches it on here. Every
/// sentence on this screen has to stay true of the listener.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/components/zad_card.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/bank/presentation/bank_access_guide_screen.dart';
import 'package:zad/shared/bank/application/bank_access_controller.dart';
import 'package:zad/shared/bank/data/notification_drain.dart';
import 'package:zad/shared/bank/domain/app_choice.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/family/data/family_repository.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/worlds/plain_world_scene.dart';
import 'package:zad/shared/worlds/world_scaffold.dart';
import 'package:zad/shared/worlds/zad_world.dart';
import 'package:zad_bank_listener/zad_bank_listener.dart';

/// The device flag: the choice was offered once.
const String kAppChoiceAskedKey = 'app_choice_asked';

/// Opens the screen.
Future<void> showAppChoice(BuildContext context) => Navigator.of(
  context,
).push<void>(MaterialPageRoute<void>(builder: (_) => const AppChoiceScreen()));

/// Once per account on this phone, to whoever has notification access: says
/// what is read now and offers the choice. A no is not asked again; home's
/// activation card keeps the way in.
Future<void> maybeAskAppChoice(BuildContext context, WidgetRef ref) async {
  try {
    final device = ref.read(localStoreProvider).device;
    if (device.get(kAppChoiceAskedKey) != null) return;
    if (!await ref.read(bankListenerProvider).isPermissionGranted()) return;
    // Not before the family is read: a child is never asked.
    if (!context.mounted ||
        ref.read(familyControllerProvider).status is FamilyUnknown ||
        ref.read(isChildRoleProvider) ||
        ref.read(kidsModeActiveProvider) ||
        device.get(kAppChoiceAskedKey) != null) {
      return;
    }
    await device.put(
      kAppChoiceAskedKey,
      ref.read(nowProvider)().toUtc().toIso8601String(),
    );
    if (!context.mounted) return;
    final l = context.l10n;
    final choose = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        icon: const Icon(Icons.verified_user_outlined),
        title: Text(l.appChoiceTitle),
        content: Text(l.appChoiceAskBody),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: Text(l.locationDiscloseDecline),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialog).pop(true),
            child: Text(l.zadStatusChoose),
          ),
        ],
      ),
    );
    if ((choose ?? false) && context.mounted) await showAppChoice(context);
  } on Object catch (e) {
    // No store or plugin (a test host).
    debugPrint('[reading] choice not offered: $e');
  }
}

/// The name the customer knows, else Android's package name.
String readableAppName(ReadableApp a) => a.label ?? a.packageName;

/// The apps listed after the suggested ones: every launchable app, the apps
/// seen notifying, and anything chosen that is gone; none of the suggested,
/// one row per package (a name beats a bare package), sorted by name.
List<ReadableApp> mergeOtherApps({
  required List<ReadableApp> suggested,
  required List<ReadableApp> launchable,
  required List<ReadableApp> seen,
  required Set<String> chosen,
}) {
  final skip = <String>{for (final a in suggested) a.packageName};
  final byPackage = <String, ReadableApp>{};
  void add(ReadableApp a) {
    if (skip.contains(a.packageName)) return;
    final old = byPackage[a.packageName];
    if (old == null || (old.label == null && a.label != null)) {
      byPackage[a.packageName] = a;
    }
  }

  launchable.forEach(add);
  seen.forEach(add);
  // Chosen but no longer installed or seen: still switchable off.
  for (final p in chosen) {
    add(ReadableApp(packageName: p));
  }
  return byPackage.values.toList()..sort(
    (a, b) =>
        readableAppName(a)
            .toLowerCase()
            .compareTo(readableAppName(b).toLowerCase()),
  );
}

/// The screen.
class AppChoiceScreen extends ConsumerStatefulWidget {
  /// Creates the screen.
  const new({super.key});

  @override
  ConsumerState<AppChoiceScreen> createState() => _AppChoiceState();
}

class _AppChoiceState extends ConsumerState<AppChoiceScreen> {
  late final AppLifecycleListener _life;
  Set<String> _chosen = <String>{};
  List<ReadableApp> _suggested = const <ReadableApp>[];
  List<ReadableApp> _others = const <ReadableApp>[];
  bool _loaded = false;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(
      onResume: () {
        unawaited(ref.read(bankAccessControllerProvider.notifier).refresh());
        unawaited(_read());
      },
    );
    unawaited(_read());
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  Future<void> _read() async {
    final listener = ref.read(bankListenerProvider);
    try {
      final chosen = (await listener.chosenApps()).toSet();
      final installed = await listener.installedApps(kSuggestedReadApps);
      final seen = await listener.seenApps();
      // Every app with a launcher icon; an older plugin or a host without it
      // still shows the rest.
      var launchable = const <ReadableApp>[];
      try {
        launchable = await listener.launchableApps();
      } on Object catch (e) {
        debugPrint('[reading] launchable apps not read: $e');
      }
      final others = mergeOtherApps(
        suggested: installed,
        launchable: launchable,
        seen: seen,
        chosen: chosen,
      );
      if (!mounted) return;
      setState(() {
        _chosen = chosen;
        _suggested = installed;
        _others = others;
        _loaded = true;
      });
    } on Object catch (e) {
      debugPrint('[reading] apps not read: $e');
      if (mounted) setState(() => _loaded = true);
    }
  }

  static String _name(ReadableApp a) => readableAppName(a);

  Future<void> _set(String package, {required bool on}) async {
    final next = <String>{..._chosen};
    on ? next.add(package) : next.remove(package);
    try {
      await ref.read(bankListenerProvider).setChosenApps(next.toList()..sort());
      if (mounted) setState(() => _chosen = next);
    } on Object catch (e) {
      debugPrint('[reading] choice not saved: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final child =
        ref.watch(isChildRoleProvider) || ref.watch(kidsModeActiveProvider);
    final granted = ref.watch(
      bankAccessControllerProvider.select((s) => s.granted),
    );
    final muted = ZadType.bodySmall.copyWith(color: ZadColors.inkMuted);

    Widget point(String text) => Padding(
      padding: const EdgeInsets.only(bottom: ZadSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Icon(
            Icons.verified_user_outlined,
            size: 18,
            color: ZadColors.green600,
          ),
          const SizedBox(width: ZadSpacing.sm),
          Expanded(child: Text(text, style: ZadType.bodySmall)),
        ],
      ),
    );

    final q = _query.trim().toLowerCase();
    bool matches(ReadableApp a) =>
        q.isEmpty ||
        _name(a).toLowerCase().contains(q) ||
        a.packageName.toLowerCase().contains(q);

    List<Widget> section(String title, List<ReadableApp> all) => <Widget>[
      if (all.where(matches).isNotEmpty) ...<Widget>[
        const SizedBox(height: ZadSpacing.lg),
        Text(title, style: ZadType.titleSmall),
        const SizedBox(height: ZadSpacing.sm),
        ZadCard(
          padding: const EdgeInsets.symmetric(vertical: ZadSpacing.xs),
          child: Material(
            type: MaterialType.transparency,
            child: Column(
              children: <Widget>[
                for (final a in all.where(matches))
                  SwitchListTile(
                    key: ValueKey<String>('read-${a.packageName}'),
                    title: Text(_name(a)),
                    value: _chosen.contains(a.packageName),
                    onChanged: (v) => unawaited(_set(a.packageName, on: v)),
                  ),
              ],
            ),
          ),
        ),
      ],
    ];

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ZadWorldScaffold(
        world: ZadWorld.profile,
        title: l.appChoiceTitle,
        scene: (loop) => PlainWorldScene(loop, ZadWorld.profile.color),
        slivers: <Widget>[
          SliverPadding(
            padding: const EdgeInsets.all(ZadSpacing.lg),
            sliver: SliverList.list(
              children: <Widget>[
                if (child)
                  Text(l.appChoiceChild, style: ZadType.bodyMedium)
                else ...<Widget>[
                  ZadCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Text(l.discPrivacySubtitle, style: ZadType.titleSmall),
                        const SizedBox(height: ZadSpacing.sm),
                        for (final line in <String>[
                          l.discPrivacyIsolated,
                          l.discPrivacyTransit,
                          l.discPrivacySharing,
                          l.discPrivacyNoSale,
                          l.discPrivacyControl,
                          l.appChoiceAlways,
                          l.appChoiceOffByDefault,
                          l.appChoiceNeverChat,
                          l.appChoiceWhatIsSent,
                          l.appChoiceAbsher,
                          l.appChoiceChildNothing,
                        ])
                          point(line),
                      ],
                    ),
                  ),
                  if (!granted) ...<Widget>[
                    const SizedBox(height: ZadSpacing.lg),
                    Text(l.appChoiceNeedsAccess, style: muted),
                    const SizedBox(height: ZadSpacing.sm),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(44, 44),
                      ),
                      onPressed: () => unawaited(openBankReading(context, ref)),
                      child: Text(l.zadStatusTurnOn),
                    ),
                  ],
                  if (_suggested.isNotEmpty || _others.isNotEmpty) ...<Widget>[
                    const SizedBox(height: ZadSpacing.lg),
                    TextField(
                      key: const ValueKey<String>('app-choice-search'),
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.search),
                        hintText: l.appChoiceSearch,
                      ),
                      onChanged: (v) => setState(() => _query = v),
                    ),
                  ],
                  ...section(l.appChoiceSuggested, _suggested),
                  ...section(l.appChoiceOthers, _others),
                  if (_loaded &&
                      _suggested.isEmpty &&
                      _others.isEmpty) ...<Widget>[
                    const SizedBox(height: ZadSpacing.lg),
                    Text(l.appChoiceEmpty, style: muted),
                  ],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
