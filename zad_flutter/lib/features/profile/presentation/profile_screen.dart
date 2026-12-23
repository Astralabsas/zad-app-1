/// حسابي as a world: the companion in its scene, one state line
/// (name · market · plan), an identity card (picture, name, member id) and the
/// settings in four groups, the account group (analysis consent, delete) and
/// sign-out — with the edit-profile page, the regional sheet (country and
/// the currency it brings, limits carried across) and the new-goal dialog.
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:zad/core/design/components/zad_network_image.dart';
import 'package:zad/core/design/foundation/squircle.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/core/money/fx.dart';
import 'package:zad/core/money/money.dart';
import 'package:zad/features/profile/presentation/account_pages.dart';
import 'package:zad/features/profile/presentation/version_line.dart';
import 'package:zad/shared/budget/data/category_budgets_store.dart';
import 'package:zad/shared/chat/application/chat_controller.dart';
import 'package:zad/shared/family/application/family_controller.dart';
import 'package:zad/shared/kids/application/kids_mode_controller.dart';
import 'package:zad/shared/market/application/market_gate_controller.dart';
import 'package:zad/shared/market/domain/market.dart';
import 'package:zad/shared/market/presentation/market_text.dart';
import 'package:zad/shared/navigation/shell_navigation.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/orb/domain/companion_state.dart';
import 'package:zad/shared/profile/application/call_name.dart';
import 'package:zad/shared/profile/application/profile_controller.dart';
import 'package:zad/shared/quota/application/attempts_balance_provider.dart';
import 'package:zad/shared/settings/application/settings_controller.dart';
import 'package:zad/shared/worlds/art/art.dart';
import 'package:zad/shared/worlds/profile_world_scene.dart';
import 'package:zad/shared/worlds/world_card.dart';
import 'package:zad/shared/worlds/world_group.dart';
import 'package:zad/shared/worlds/world_scaffold.dart';
import 'package:zad/shared/worlds/zad_world.dart';

/// Opens the profile.
Future<void> showProfileScreen(BuildContext context) => Navigator.of(context)
    .push<void>(MaterialPageRoute<void>(builder: (_) => const ProfileScreen()));

void _say(BuildContext context, String text) =>
    ScaffoldMessenger.maybeOf(context)
        ?.showSnackBar(SnackBar(content: Text(text)));

/// The profile.
class ProfileScreen extends ConsumerWidget {
  /// Creates the screen.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final view = ref.watch(profileControllerProvider);
    // One resolver everywhere (call_name.dart): the name given in «أناديك
    // بإيه؟», else the account's, else a neutral word. Never the email's
    // local part title-cased (QA 2026-12-07: «Qa-test-ui1»).
    final shownName = ref.watch(customerCallNameProvider) ?? l.shellZadUser;
    final market = marketFor(
      ref.watch(settingsControllerProvider.select((v) => v.settings?.country)),
    );
    final tier = ref.watch(
      attemptsBalanceProvider.select((v) => v.asData?.value?.tier),
    );
    final plan = switch (tier) {
      'starter' => l.profilePlanBasic,
      'plus' => l.profilePlanPlus,
      'pro' => l.profilePlanUltra,
      'free' => l.profilePlanFree,
      _ => null,
    };
    final paid = tier == 'starter' || tier == 'plus' || tier == 'pro';
    final color = ZadWorld.profile.color;
    // market · plan — whichever is known; the name is on the card below.
    final about = <String>[
      ?market == null ? null : l.marketName(market.country),
      ?plan,
    ].join(' · ');
    Widget row(
      ZadIconArt art,
      String title,
      String subtitle,
      Widget Function() page,
    ) => ZadWorldMenuRow(
      art: art,
      color: color,
      title: title,
      subtitle: subtitle,
      onTap: () =>
          Navigator.of(context)
              .push<void>(MaterialPageRoute<void>(builder: (_) => page())),
    );
    return Scaffold(
      backgroundColor: ZadColors.canvasMid,
      body: SafeArea(
        bottom: false,
        child: ZadWorldScaffold(
          world: ZadWorld.profile,
          // The doors are the whole map: no second strip of links.
          showLinks: false,
          title: l.worldLabelProfile,
          stateLine: about.isEmpty ? null : about,
          scene: (loop) => ProfileWorldScene(loop, plan: paid ? plan : null),
          zado: ZadWorldZado(
            left: 140,
            state: paid ? CompanionState.celebrating : CompanionState.happy,
          ),
          onRefresh: ref.read(profileControllerProvider.notifier).refresh,
          slivers: <Widget>[
            SliverPadding(
              padding: const EdgeInsets.symmetric(
                horizontal: ZadSpacing.gutter,
              ),
              sliver: SliverList.list(
                children: <Widget>[
                  _Header(view: view, name: shownName),
                  const SizedBox(height: ZadSpacing.lg),
                  const _KidsModeCard(),
                  // The six doors, each one page (owner 2026-12-20: the app
                  // was a maze), and support.
                  ZadWorldGroup(
                    children: <Widget>[
                      row(
                        ZadIconArt.person,
                        l.acctMyDetails,
                        l.acctMyDetailsSub,
                        MyDetailsPage.new,
                      ),
                      ZadWorldMenuRow(
                        art: ZadIconArt.crown,
                        color: color,
                        title: l.acctSubscription,
                        subtitle: l.acctSubscriptionSub,
                        onTap: () =>
                            unawaited(ZadScreens.showPaywallScreen(context)),
                      ),
                      row(
                        ZadIconArt.bell,
                        l.acctNotifications,
                        l.acctNotificationsSub,
                        NotificationsAccountPage.new,
                      ),
                      row(
                        ZadIconArt.shield,
                        l.acctPrivacy,
                        l.acctPrivacySub,
                        PrivacyAccountPage.new,
                      ),
                      row(
                        ZadIconArt.sun,
                        l.acctKnow,
                        l.acctKnowSub,
                        KnowZadPage.new,
                      ),
                      row(
                        ZadIconArt.wrench,
                        l.settingsWorldTitle,
                        l.acctSettingsSub,
                        SettingsAccountPage.new,
                      ),
                      // One tap away, as in the old app: a person with a
                      // problem does not look for it under «know Zad».
                      ZadWorldMenuRow(
                        key: const ValueKey<String>('profile-support'),
                        art: ZadIconArt.heart,
                        color: color,
                        title: l.prfSupportTitle,
                        subtitle: l.prfSupportSubtitle,
                        onTap: () => unawaited(
                          ZadScreens.showHelpSupportScreen(context),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(
                    height: 52,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: ZadColors.terracottaRust.withValues(
                          alpha: 0.12,
                        ),
                        foregroundColor: ZadColors.terracottaRust,
                        shape: const StadiumBorder(),
                      ),
                      onPressed: () =>
                          unawaited(ZadScreens.confirmAndSignOut(context, ref)),
                      icon: const Icon(ZadIcons.leave, size: 20),
                      label: Text(l.prfSignOut),
                    ),
                  ),
                  const VersionLine(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Exports the account's data as a JSON file and offers to share it.
Future<void> exportMyData(BuildContext context, WidgetRef ref) async {
  final navigator = Navigator.of(context);
  final messenger = ScaffoldMessenger.maybeOf(context);
  final failed = context.l10n.profileExportFailed;
  final subject = context.l10n.profileExportSubject;
  unawaited(
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    ),
  );
  final json = await ref
      .read(profileControllerProvider.notifier)
      .exportMyData();
  String? path;
  if (json != null) {
    try {
      final dir = await getTemporaryDirectory();
      final day = DateTime.now().toIso8601String().substring(0, 10);
      final file = File('${dir.path}/zad-data-$day.json');
      await file.writeAsString(json);
      path = file.path;
    } on Object {
      path = null;
    }
  }
  if (!navigator.mounted) return;
  navigator.pop();
  if (path == null) {
    messenger?.showSnackBar(SnackBar(content: Text(failed)));
    return;
  }
  await SharePlus.instance.share(
    ShareParams(
      files: <XFile>[XFile(path, mimeType: 'application/json')],
      subject: subject,
    ),
  );
}

/// Asks, then deletes the account.
Future<void> deleteAccount(BuildContext context, WidgetRef ref) async {
  final sure = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(
        context.l10n.prfDeleteAccountTitle,
        style: TextStyle(color: ZadColors.terracottaRust),
      ),
      content: Text(context.l10n.prfDeleteBody),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(c).pop(false),
          child: Text(context.l10n.commonCancel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: ZadColors.terracottaRust,
          ),
          onPressed: () => Navigator.of(c).pop(true),
          child: Text(context.l10n.prfDeleteConfirm),
        ),
      ],
    ),
  );
  if (!(sure ?? false) || !context.mounted) return;
  final navigator = Navigator.of(context);
  final messenger = ScaffoldMessenger.maybeOf(context);
  final failedText = context.l10n.prfDeleteFailed;
  unawaited(
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    ),
  );
  final deleted = await ref
      .read(profileControllerProvider.notifier)
      .deleteAccount();
  if (!navigator.mounted) return;
  navigator.pop();
  if (deleted) {
    navigator.popUntil((r) => r.isFirst);
  } else {
    messenger?.showSnackBar(SnackBar(content: Text(failedText)));
  }
}

/// Kotlin's `NewLifeGoalDialog`: the goal goes to زاد as a chat message.
Future<void> startNewGoal(BuildContext context, WidgetRef ref) async {
  final languageCode = Localizations.localeOf(context).languageCode;
  final goal = await showDialog<(String, String, String)>(
    context: context,
    builder: (_) => _NewGoalDialog(
      country: ref.read(settingsControllerProvider).settings?.country,
    ),
  );
  if (goal == null || !context.mounted) return;
  final (title, metric, deadline) = goal;
  final prompt = composeNewGoalPrompt(
    languageCode: languageCode,
    title: title,
    metric: metric,
    deadline: deadline,
  );
  unawaited(ref.read(chatControllerProvider.notifier).send(prompt));
  ref.read(shellNavigationProvider.notifier).open(ShellTab.chat);
  Navigator.of(context).popUntil((r) => r.isFirst);
}

/// Composes a user-facing prompt for a new goal in [languageCode].
String composeNewGoalPrompt({
  required String languageCode,
  required String title,
  String metric = '',
  String deadline = '',
}) {
  final m = metric.trim();
  final d = deadline.trim();
  switch (languageCode) {
    case 'en':
      final b = StringBuffer('Add a new goal: "$title"');
      if (m.isNotEmpty) b.write(', metric: $m');
      if (d.isNotEmpty) b.write(', target date: $d');
      b.write(', and break it down into recurring steps or tasks for me.');
      return '$b';
    case 'tr':
      final b = StringBuffer('Yeni bir hedef ekle: "$title"');
      if (m.isNotEmpty) b.write(', ölçüt: $m');
      if (d.isNotEmpty) b.write(', hedef tarih: $d');
      b.write(', ve bunu benim için düzenli görevlere böl.');
      return '$b';
    default:
      // l10n: data-begin
      final b = StringBuffer('أضف لي هدفاً جديداً: «$title»');
      if (m.isNotEmpty) b.write('، والمقياس: $m');
      if (d.isNotEmpty) b.write('، والموعد المستهدف: $d');
      b.write('، وقسّمه إلى خطوات ومهام متكررة تناسبني.');
      // l10n: data-end
      return '$b';
  }
}

/// The identity card at the top of the body: the picture (tap to change
/// it), the name (tap to edit it) and the `#ZAD-` member id.
class _Header extends ConsumerWidget {
  const new({required this.view, required this.name});

  final ProfileView view;

  /// The shown name, from `customerCallNameProvider`.
  final String name;

  Future<void> _pickAvatar(BuildContext context, WidgetRef ref) async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 512,
      maxHeight: 512,
      imageQuality: 85,
    );
    if (file == null) return;
    final ok = await ref
        .read(profileControllerProvider.notifier)
        .setAvatar(await file.readAsBytes());
    if (context.mounted) {
      _say(context, ok ? context.l10n.prfSaved : context.l10n.prfSaveFailed);
    }
  }

  Future<void> _editName(BuildContext context, WidgetRef ref) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) =>
          _EditNameDialog(current: ref.read(customerCallNameProvider) ?? ''),
    );
    if (name == null || !context.mounted) return;
    final ok = await ref.read(profileControllerProvider.notifier).setName(name);
    if (context.mounted) {
      _say(context, ok ? context.l10n.prfSaved : context.l10n.prfSaveFailed);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final avatar = view.avatarUrl;
    final initial = (name.characters.firstOrNull ?? '?').toUpperCase();
    final color = ZadWorld.profile.color;
    final letter = Text(
      initial,
      style: ZadType.headlineMedium.copyWith(color: color),
    );
    return ZadWorldCard(
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 64,
            height: 64,
            child: Stack(
              children: <Widget>[
                Positioned.fill(
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: view.isUploading
                        ? null
                        : () => unawaited(_pickAvatar(context, ref)),
                    child: Container(
                      clipBehavior: Clip.antiAlias,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: color.withValues(alpha: 0.12),
                      ),
                      child: avatar != null && avatar.isNotEmpty
                          ? ZadNetworkImage(
                              avatar,
                              width: 64,
                              height: 64,
                              fit: BoxFit.cover,
                              fallback: letter,
                            )
                          : letter,
                    ),
                  ),
                ),
                PositionedDirectional(
                  bottom: 0,
                  end: 0,
                  child: CircleAvatar(
                    radius: 11,
                    backgroundColor: color,
                    child: const Icon(
                      ZadIcons.edit,
                      size: 12,
                      color: Colors.white,
                    ),
                  ),
                ),
                if (view.isUploading)
                  Positioned.fill(
                    child: Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.black.withValues(alpha: 0.4),
                      ),
                      padding: const EdgeInsets.all(18),
                      child: const CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: ZadSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => unawaited(_editName(context, ref)),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 44),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: ZadType.titleLarge,
                      ),
                    ),
                  ),
                ),
                if (view.shortId.isNotEmpty)
                  Text(
                    '#ZAD-${view.shortId}',
                    textDirection: TextDirection.ltr,
                    style: ZadType.labelSmall.copyWith(
                      color: ZadColors.inkMuted,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EditNameDialog extends StatefulWidget {
  const new({required this.current});

  final String current;

  @override
  State<_EditNameDialog> createState() => _EditNameDialogState();
}

class _EditNameDialogState extends State<_EditNameDialog> {
  late final TextEditingController _name = TextEditingController(
    text: widget.current,
  );

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      context.l10n.prfEditNameTitle,
      style: ZadType.titleLarge.copyWith(color: ZadColors.green700),
    ),
    content: TextField(
      controller: _name,
      autofocus: true,
      decoration: InputDecoration(labelText: context.l10n.quickName),
    ),
    actions: <Widget>[
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(context.l10n.commonCancel),
      ),
      FilledButton(
        onPressed: () {
          if (_name.text.trim().isNotEmpty) {
            Navigator.of(context).pop(_name.text.trim());
          }
        },
        child: Text(context.l10n.commonSave),
      ),
    ],
  );
}

class _NewGoalDialog extends StatefulWidget {
  const new({required this.country});

  /// Kotlin's `values-ar-rEG` metric hint says جنيه, `values-ar-rSA` ريال.
  final String? country;

  @override
  State<_NewGoalDialog> createState() => _NewGoalDialogState();
}

class _NewGoalDialogState extends State<_NewGoalDialog> {
  final TextEditingController _title = TextEditingController();
  final TextEditingController _metric = TextEditingController();
  final TextEditingController _deadline = TextEditingController();

  @override
  void dispose() {
    _title.dispose();
    _metric.dispose();
    _deadline.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(context.l10n.prfNewGoalTitle),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          TextField(
            controller: _title,
            autofocus: true,
            decoration: InputDecoration(labelText: context.l10n.prfGoalName),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _metric,
            decoration: InputDecoration(
              labelText: switch (widget.country?.toUpperCase()) {
                'EG' => context.l10n.prfGoalMetricEg,
                'SA' => context.l10n.prfGoalMetricSa,
                _ => context.l10n.prfGoalMetricOther,
              },
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _deadline,
            decoration: InputDecoration(
              labelText: context.l10n.prfGoalDeadline,
              hintText: context.l10n.prfGoalDeadlineHint,
            ),
          ),
        ],
      ),
    ),
    actions: <Widget>[
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(context.l10n.commonCancel),
      ),
      TextButton(
        onPressed: _title.text.trim().isEmpty
            ? null
            : () => Navigator.of(context).pop((
                _title.text.trim(),
                _metric.text.trim(),
                _deadline.text.trim(),
              )),
        child: Text(context.l10n.prfGoalSave),
      ),
    ],
  );
}

// ── Edit profile ────────────────────────────────────────────────────────────

/// Kotlin's `EditProfileScreen`: the email (read-only) and the name the
/// family sees.
class EditProfileScreen extends ConsumerStatefulWidget {
  /// Creates the screen.
  const new({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  late final TextEditingController _alias = TextEditingController(
    text: ref.read(profileControllerProvider).name ?? '',
  );
  bool _saving = false;

  @override
  void dispose() {
    _alias.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_alias.text.trim().isEmpty) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _saving = true);
    final ok = await ref
        .read(profileControllerProvider.notifier)
        .setName(_alias.text);
    if (!mounted) return;
    setState(() => _saving = false);
    _say(context, ok ? context.l10n.prfSaved : context.l10n.prfSaveFailed);
    if (ok) {
      await HapticFeedback.mediumImpact();
      if (mounted) Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final view = ref.watch(profileControllerProvider);
    final letter =
        (_alias.text.trim().isNotEmpty ? _alias.text.trim() : view.email)
            .characters
            .firstOrNull
            ?.toUpperCase() ??
        '?';
    return DecoratedBox(
      decoration: BoxDecoration(gradient: ZadColors.canvas),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: Text(context.l10n.prfEditProfileTitle)),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: <Widget>[
            Center(
              child: CircleAvatar(
                radius: 48,
                backgroundColor: ZadColors.mint100,
                child: Text(
                  letter,
                  style: ZadType.headlineLarge.copyWith(
                    color: ZadColors.green700,
                  ),
                ),
              ),
            ),
            const SizedBox(height: ZadSpacing.xl),
            // TextFormField owns its controller: a TextEditingController built
            // here was a new, never-disposed one on every keystroke in the
            // alias field below (each one rebuilds this screen).
            TextFormField(
              initialValue: view.email,
              enabled: false,
              textDirection: TextDirection.ltr,
              decoration: InputDecoration(labelText: context.l10n.authEmail),
            ),
            const SizedBox(height: ZadSpacing.lg),
            TextField(
              controller: _alias,
              decoration: InputDecoration(
                labelText: context.l10n.prfAliasLabel,
                hintText: context.l10n.prfAliasHint,
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: ZadSpacing.xxl),
            SizedBox(
              height: 54,
              child: FilledButton(
                onPressed: _saving ? null : () => unawaited(_save()),
                child: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(context.l10n.prfSaveChanges),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Regional ────────────────────────────────────────────────────────────────

/// Kotlin's `RegionalSettingsSheet`: the country, and the currency it brings.
///
/// Changing country carries the monthly limit and the category budgets into
/// the new currency (Kotlin's `convertLimitsForMarketChange`) — a limit left
/// in the old currency's figures would mean a different amount of money.
Future<void> showRegionalSheet(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: ZadColors.surface,
      shape: zadSquircle(ZadRadii.sheet),
      builder: (_) => const _RegionalSheet(),
    );

class _RegionalSheet extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsControllerProvider).settings;
    final current = marketFor(settings?.country);
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.8,
      maxChildSize: 0.95,
      builder: (_, scroll) => ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(20, ZadSpacing.xl, 20, 32),
        children: <Widget>[
          Text(context.l10n.prfRegionalTitle, style: ZadType.titleLarge),
          const SizedBox(height: 20),
          Text(context.l10n.authCountry, style: ZadType.titleSmall),
          const SizedBox(height: ZadSpacing.sm),
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: ZadSpacing.sm,
            crossAxisSpacing: ZadSpacing.sm,
            childAspectRatio: 1.3,
            children: <Widget>[
              for (final m in kMarkets)
                _MarketTile(
                  market: m,
                  selected: m.country == current?.country,
                  onTap: m.country == current?.country
                      ? null
                      : () => unawaited(_change(context, ref, current, m)),
                ),
            ],
          ),
          const SizedBox(height: ZadSpacing.xl),
          Text(context.l10n.prfCurrency, style: ZadType.titleSmall),
          const SizedBox(height: ZadSpacing.sm),
          Text(
            current == null
                ? '—'
                : <String>{
                    context.currencyOf(current),
                    current.currency,
                  }.join(' · '),
            style: ZadType.headlineMedium.copyWith(color: ZadColors.green700),
          ),
          const SizedBox(height: ZadSpacing.xs),
          Text(
            context.l10n.prfCurrencyAuto,
            style: ZadType.labelSmall.copyWith(color: ZadColors.inkMuted),
          ),
        ],
      ),
    );
  }

  Future<void> _change(
    BuildContext context,
    WidgetRef ref,
    Market? from,
    Market to,
  ) async {
    final settings = ref.read(settingsControllerProvider).settings;
    final limit = settings?.monthlyLimit ?? 0;
    final rate = from == null
        ? null
        : convertCurrency(1, from.currency, to.currency);
    final converted = rate == null ? null : (limit * rate).asMoney;
    final sure = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(
          context.l10n.prfChangeCountryTitle(
            context.l10n.marketName(to.country),
          ),
        ),
        content: Text(
          <String>[
            context.l10n.prfCurrencyWillBe(context.currencyOf(to), to.currency),
            if (limit > 0 && converted != null)
              context.l10n.prfLimitConverted(
                '${limit.asMoney} ${context.currencyOf(from)}',
                '$converted ${context.currencyOf(to)}',
              )
            else if (limit > 0)
              context.l10n.prfNoRate,
          ].join('\n\n'),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(c).pop(false),
            child: Text(context.l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(c).pop(true),
            child: Text(context.l10n.prfChange),
          ),
        ],
      ),
    );
    if (!(sure ?? false)) return;
    await ref.read(marketGateProvider.notifier).choose(to);
    if (rate != null) {
      if (limit > 0 && converted != null) {
        await ref
            .read(settingsControllerProvider.notifier)
            .setMonthlyLimit(converted);
      }
      final store = ref.read(categoryBudgetsStoreProvider);
      for (final MapEntry(key: category, value: amount)
          in store.read().entries) {
        if (amount > 0) await store.write(category, (amount * rate).asMoney);
      }
    }
    if (context.mounted) _say(context, context.l10n.prfSaved);
  }
}

class _MarketTile extends StatelessWidget {
  const new({required this.market, required this.selected, this.onTap});

  final Market market;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: selected ? ZadColors.mint100 : ZadColors.surfaceLow,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(ZadRadii.chip),
      side: BorderSide(
        color: selected ? ZadColors.green700 : ZadColors.outline,
        width: selected ? 1.5 : 1,
      ),
    ),
    child: InkWell(
      borderRadius: BorderRadius.circular(ZadRadii.chip),
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Text(market.flag, style: const TextStyle(fontSize: 22)),
          const SizedBox(height: 2),
          Text(
            context.l10n.marketName(market.country),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: ZadType.labelMedium,
          ),
          Text(
            market.currency,
            style: ZadType.labelSmall.copyWith(color: ZadColors.inkMuted),
          ),
        ],
      ),
    ),
  );
}

/// Kotlin's kids-mode card under the header: an admin hands the phone to a
/// child (asking for a PIN first if none is set, so the child cannot set
/// one at the exit), and a child whose lock a parent lifted can put it back.
class _KidsModeCard extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final family = ref.watch(familyControllerProvider);
    final isAdmin = family.isAdmin;
    final isChild = ref.watch(isChildRoleProvider);
    final unlocked = ref.watch(kidsModeProvider.select((s) => s.pinUnlocked));
    final manual = ref.watch(kidsModeProvider.select((s) => s.manual));
    if (isChild && unlocked) {
      return _KidsCard(
        child: ZadWorldMenuRow(
          art: ZadIconArt.shield,
          color: ZadWorld.profile.color,
          title: context.l10n.prfKidsRelockTitle,
          subtitle: context.l10n.prfKidsRelockSubtitle,
          onTap: () => ref.read(kidsModeProvider.notifier).relock(),
        ),
      );
    }
    if (!isAdmin) return const SizedBox.shrink();
    Future<void> enter() async {
      final kids = ref.read(kidsModeProvider.notifier);
      if (!kids.hasPin && !await ZadScreens.showPinPrompt(context)) return;
      kids.setManual(active: true);
      if (context.mounted) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    }

    return _KidsCard(
      child: ZadWorldMenuRow(
        art: ZadIconArt.school,
        color: ZadWorld.profile.color,
        title: context.l10n.prfKidsEnterTitle,
        subtitle: context.l10n.prfKidsEnterSubtitle,
        onTap: () => unawaited(enter()),
        trailing: Switch(
          value: manual,
          onChanged: (on) => on ? unawaited(enter()) : null,
        ),
      ),
    );
  }
}

class _KidsCard extends StatelessWidget {
  const new({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: ZadSpacing.lg),
    child: ZadWorldCard(
      child: Material(type: MaterialType.transparency, child: child),
    ),
  );
}
