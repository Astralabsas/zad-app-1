/// The shell's chrome: the header over its four pages and the menu behind it.
library;

import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/app/shell/zad_tour.dart';
import 'package:zad/core/design/components/zad_network_image.dart';
import 'package:zad/core/design/components/zad_pulses.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
import 'package:zad/core/design/tokens/zad_motion.dart';
import 'package:zad/core/design/tokens/zad_shell_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/home/presentation/sections_grid.dart';
import 'package:zad/shared/companion/application/companion_controller.dart';
import 'package:zad/shared/companion/presentation/companion_text.dart';
import 'package:zad/shared/orb/presentation/companion_orb.dart';
import 'package:zad/shared/worlds/art/art.dart';
import 'package:zad/shared/worlds/world_row.dart';
import 'package:zad/shared/worlds/zad_world.dart';

/// Kotlin's `textTertiary`.
Color get _textTertiary => ZadColors.textTertiary;

/// Kotlin's `error` (`ZadTerracottaRust`).
Color get _danger => ZadColors.terracottaRust;

// ── header ───────────────────────────────────────────────────────────────────

/// The four-tab header, the design's one row: the menu, the page's name once,
/// then round 44dp buttons. No bar of its own: it sits on the look's
/// background, and over the page on the living Today.
class ZadSlimHeader extends StatelessWidget {
  /// Creates the header.
  const new({
    required this.title,
    required this.onOpenDrawer,
    required this.onNotifications,
    required this.onAvatar,
    required this.fold,
    this.hasUnreadNotifications = false,
    this.avatarUrl,
    this.balance,
    this.season,
    this.titleWithScroll = false,
    this.overPage = false,
    super.key,
  });

  /// The row's height under the status bar.
  static const double height = 64;

  /// The page's name.
  final String title;

  /// The menu button.
  final VoidCallback onOpenDrawer;

  /// The bell.
  final VoidCallback onNotifications;

  /// The person.
  final VoidCallback onAvatar;

  /// How far the page has scrolled, 0 to 1.
  final ValueListenable<double> fold;

  /// Shakes the bell and shows its dot.
  final bool hasUnreadNotifications;

  /// The picture, when there is one.
  final String? avatarUrl;

  /// The attempts balance (`AttemptsChip`).
  final Widget? balance;

  /// The occasion's colours behind the row; null on a plain day.
  final Widget? season;

  /// The page opens with its own greeting: the name shows once it scrolls.
  final bool titleWithScroll;

  /// The page draws under this row: clear until it scrolls.
  final bool overPage;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final url = avatarUrl;
    final person = ZadArt.icon(ZadIconArt.person, size: 26);
    final row = SafeArea(
      bottom: false,
      child: SizedBox(
        height: height,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: <Widget>[
              _Round(
                key: ZadTourKeys.more,
                label: context.l10n.navMore,
                onTap: onOpenDrawer,
                child: Icon(
                  Icons.menu,
                  size: 24,
                  color: theme.colorScheme.onSurface,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ValueListenableBuilder<double>(
                  valueListenable: fold,
                  builder: (_, t, child) =>
                      Opacity(opacity: titleWithScroll ? t : 1, child: child),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      title,
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 27,
                        height: 1.3,
                        fontWeight: FontWeight.w800,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ?balance,
              KeyedSubtree(
                key: ZadTourKeys.bell,
                child: _Round(
                  label: context.l10n.drawerNotifications,
                  onTap: onNotifications,
                  dot: hasUnreadNotifications,
                  child: ZadBellShake(
                    enabled: hasUnreadNotifications,
                    child: ZadArt.icon(ZadIconArt.bell, size: 24),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _Round(
                label: context.l10n.shellOpenProfile,
                onTap: onAvatar,
                child: url == null || url.isEmpty
                    ? person
                    : ZadNetworkImage(
                        url,
                        width: 44,
                        height: 44,
                        fit: BoxFit.cover,
                        fallback: Center(child: person),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
    final layered = season == null
        ? row
        : Stack(
            children: <Widget>[
              Positioned.fill(child: season!),
              row,
            ],
          );
    if (!overPage) return layered;
    return ValueListenableBuilder<double>(
      valueListenable: fold,
      builder: (_, t, child) => ColoredBox(
        color: theme.scaffoldBackgroundColor.withValues(alpha: t),
        child: child,
      ),
      child: layered,
    );
  }
}

class _Round extends StatelessWidget {
  const new({
    required this.label,
    required this.onTap,
    required this.child,
    this.dot = false,
    super.key,
  });

  final String label;
  final VoidCallback onTap;
  final Widget child;
  final bool dot;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    child: Stack(
      children: <Widget>[
        Material(
          color: Theme.of(context).colorScheme.surface,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: SizedBox.square(dimension: 44, child: Center(child: child)),
          ),
        ),
        if (dot)
          PositionedDirectional(
            top: 2,
            end: 2,
            child: SizedBox.square(
              dimension: 9,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: _danger,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// How far the header has scrolled before the large title has folded away.
const double headerFoldDistance = 56;

/// 44dp, primary at 12%, the picture cropped into it or the person glyph.
class _Avatar extends StatelessWidget {
  const new({required this.url, required this.onTap, this.initial});

  final String? url;
  final VoidCallback onTap;
  final String? initial;

  @override
  Widget build(BuildContext context) {
    final u = url;
    final fallback = initial != null
        ? Text(
            initial!,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: kShellPrimary,
            ),
          )
        : Icon(Icons.person, size: 20, color: kShellPrimary);
    return Semantics(
      button: true,
      label: context.l10n.shellOpenProfile,
      child: Material(
        color: kShellPrimary.withValues(alpha: 0.12),
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox.square(
            dimension: 44,
            child: u == null || u.isEmpty
                ? Center(child: fallback)
                : ZadNetworkImage(
                    u,
                    fit: BoxFit.cover,
                    // Kotlin's placeholder and error are the same default
                    // avatar; here the glyph stands in for it.
                    fallback: Center(child: fallback),
                  ),
          ),
        ),
      ),
    );
  }
}

// ── drawer ───────────────────────────────────────────────────────────────────

/// One row of the drawer.
@immutable
class ZadDrawerEntry {
  /// Creates a row.
  const new({
    required this.id,
    required this.icon,
    required this.label,
    this.accent = ZadSectionAccent.slate,
    this.group,
  });

  /// The route it opens.
  final String id;

  /// Its glyph.
  final IconData icon;

  /// Its name, in the app's language.
  final String Function(ZadL10n) label;

  /// The colour of its tile — the section's own, as on the home grid.
  final Color accent;

  /// The heading it sits under; a change of group starts a new heading.
  final String Function(ZadL10n)? group;
}

// The drawer's names, resolved in the app's language when drawn.
String _navHome(ZadL10n l) => ZadWorld.home.label(l);
String _drawerCompanion(ZadL10n l) => ZadWorld.comp.label(l);
String _drawerBrain(ZadL10n l) => ZadWorld.brain.label(l);
String _drawerAppointments(ZadL10n l) => ZadWorld.appt.label(l);
String _drawerPlaces(ZadL10n l) => ZadWorld.places.label(l);
String _drawerObligations(ZadL10n l) => ZadWorld.subs.label(l);
String _drawerPlans(ZadL10n l) => ZadWorld.prem.label(l);
String _navHomeStock(ZadL10n l) => ZadWorld.inv.label(l);
String _drawerShopping(ZadL10n l) => ZadWorld.shop.label(l);
String _drawerPharmacy(ZadL10n l) => ZadWorld.ph.label(l);
String _drawerMaintenance(ZadL10n l) => ZadWorld.maint.label(l);
String _drawerDocuments(ZadL10n l) => ZadWorld.docs.label(l);
String _drawerNearby(ZadL10n l) => l.drawerNearby;
String _drawerTasbiha(ZadL10n l) => ZadWorld.tas.label(l);
String _drawerNotifications(ZadL10n l) => ZadWorld.notif.label(l);
String _drawerAccount(ZadL10n l) => ZadWorld.profile.label(l);
String _drawerGroupZad(ZadL10n l) => l.drawerGroupZad;
String _drawerGroupMoney(ZadL10n l) => l.drawerGroupMoney;

String _allSections(ZadL10n l) => l.allSectionsTitle;
String _drawerRoomHome(ZadL10n l) => l.drawerRoomHome;
String _roomFamily(ZadL10n l) => l.worldLabelFamily;
String _drawerFamilyMembers(ZadL10n l) => l.drawerFamilyMembers;
String _drawerReceipt(ZadL10n l) => l.drawerReceipt;
String _drawerSavings(ZadL10n l) => l.drawerSavings;
String _drawerSettings(ZadL10n l) => l.profileSettingsTitle;
String _drawerEmergency(ZadL10n l) => l.emergencyCardTitle;
String _drawerPrayer(ZadL10n l) => l.prayerTitle;
String _drawerFamilyChat(ZadL10n l) => l.familyChatCardTitle;
String _drawerStatement(ZadL10n l) => ZadWorld.stmt.label(l);
String _wLabel(ZadL10n l, ZadWorld w) => w.label(l);
String _worldPrices(ZadL10n l) => _wLabel(l, ZadWorld.prices);
String _worldOffers(ZadL10n l) => _wLabel(l, ZadWorld.offers);
String _worldChef(ZadL10n l) => _wLabel(l, ZadWorld.chef);
String _worldAch(ZadL10n l) => _wLabel(l, ZadWorld.ach);
String _worldGames(ZadL10n l) => _wLabel(l, ZadWorld.games);
String _worldMoney(ZadL10n l) => ZadWorld.budget.label(l);

/// The drawer as a house map (plan 5.8, owner-approved board «Rooms»): five
/// rooms, every screen at most two taps away. Used when `new_nav_enabled` is
/// on. Left out for want of a screen of their own: المهام (it lives inside
/// عيلتي) and الاشتراكات (one screen with التزاماتي).
const List<ZadDrawerEntry> zadHouseMapEntries = <ZadDrawerEntry>[
  ZadDrawerEntry(
    id: 'home',
    icon: Icons.home_rounded,
    label: _navHome,
    accent: ZadSectionAccent.emerald,
  ),
  ZadDrawerEntry(
    id: 'all_sections',
    icon: Icons.apps_rounded,
    label: _allSections,
  ),
  // الفلوس
  ZadDrawerEntry(
    id: 'budget',
    icon: Icons.account_balance_wallet,
    label: _worldMoney,
    accent: ZadSectionAccent.green,
    group: _drawerGroupMoney,
  ),
  ZadDrawerEntry(
    id: 'subscriptions',
    icon: Icons.credit_card,
    label: _drawerObligations,
    accent: ZadSectionAccent.blue,
    group: _drawerGroupMoney,
  ),
  ZadDrawerEntry(
    id: 'savings',
    icon: Icons.savings,
    label: _drawerSavings,
    accent: ZadSectionAccent.green,
    group: _drawerGroupMoney,
  ),
  ZadDrawerEntry(
    id: 'statement',
    icon: Icons.receipt_long,
    label: _drawerStatement,
    group: _drawerGroupMoney,
  ),
  ZadDrawerEntry(
    id: 'receipt',
    icon: Icons.document_scanner,
    label: _drawerReceipt,
    group: _drawerGroupMoney,
  ),
  ZadDrawerEntry(
    id: 'prices',
    icon: Icons.sell,
    label: _worldPrices,
    accent: ZadSectionAccent.green,
    group: _drawerGroupMoney,
  ),
  ZadDrawerEntry(
    id: 'deals',
    icon: Icons.storefront,
    label: _drawerNearby,
    accent: ZadSectionAccent.teal,
    group: _drawerGroupMoney,
  ),
  ZadDrawerEntry(
    id: 'offers',
    icon: Icons.card_giftcard,
    label: _worldOffers,
    accent: ZadSectionAccent.amber,
    group: _drawerGroupMoney,
  ),
  // البيت
  ZadDrawerEntry(
    id: 'inventory',
    icon: Icons.kitchen,
    label: _navHomeStock,
    accent: ZadSectionAccent.emerald,
    group: _drawerRoomHome,
  ),
  ZadDrawerEntry(
    id: 'shopping',
    icon: Icons.shopping_cart,
    label: _drawerShopping,
    accent: ZadSectionAccent.brown,
    group: _drawerRoomHome,
  ),
  ZadDrawerEntry(
    id: 'pharmacy',
    icon: Icons.local_pharmacy,
    label: _drawerPharmacy,
    accent: ZadSectionAccent.rose,
    group: _drawerRoomHome,
  ),
  ZadDrawerEntry(
    id: 'chef',
    icon: Icons.restaurant,
    label: _worldChef,
    accent: ZadSectionAccent.amber,
    group: _drawerRoomHome,
  ),
  ZadDrawerEntry(
    id: 'maintenance',
    icon: Icons.build,
    label: _drawerMaintenance,
    group: _drawerRoomHome,
  ),
  ZadDrawerEntry(
    id: 'documents',
    icon: Icons.badge_outlined,
    label: _drawerDocuments,
    accent: ZadSectionAccent.indigo,
    group: _drawerRoomHome,
  ),
  // العيلة
  ZadDrawerEntry(
    id: 'family',
    icon: Icons.family_restroom,
    label: _drawerFamilyMembers,
    accent: ZadSectionAccent.violet,
    group: _roomFamily,
  ),
  ZadDrawerEntry(
    id: 'family_chat',
    icon: Icons.forum,
    label: _drawerFamilyChat,
    accent: ZadSectionAccent.violet,
    group: _roomFamily,
  ),
  ZadDrawerEntry(
    id: 'appointments',
    icon: Icons.event,
    label: _drawerAppointments,
    accent: ZadSectionAccent.indigo,
    group: _roomFamily,
  ),
  ZadDrawerEntry(
    id: 'achievements',
    icon: Icons.star,
    label: _worldAch,
    accent: ZadSectionAccent.amber,
    group: _roomFamily,
  ),
  ZadDrawerEntry(
    id: 'emergency',
    icon: Icons.medical_services_outlined,
    label: _drawerEmergency,
    accent: ZadSectionAccent.rose,
    group: _roomFamily,
  ),
  // زاد
  ZadDrawerEntry(
    id: 'assistant',
    icon: Icons.psychology,
    label: _drawerBrain,
    accent: ZadSectionAccent.teal,
    group: _drawerGroupZad,
  ),
  ZadDrawerEntry(
    id: 'companion',
    icon: Icons.pets_rounded,
    label: _drawerCompanion,
    accent: ZadSectionAccent.amber,
    group: _drawerGroupZad,
  ),
  ZadDrawerEntry(
    id: 'games',
    icon: Icons.sports_esports,
    label: _worldGames,
    accent: ZadSectionAccent.blue,
    group: _drawerGroupZad,
  ),
  ZadDrawerEntry(
    id: 'tasbiha',
    icon: Icons.park,
    label: _drawerTasbiha,
    accent: ZadSectionAccent.green,
    group: _drawerGroupZad,
  ),
  ZadDrawerEntry(
    id: 'prayer',
    icon: Icons.mosque,
    label: _drawerPrayer,
    accent: ZadSectionAccent.violet,
    group: _drawerGroupZad,
  ),
  ZadDrawerEntry(
    id: 'places',
    icon: Icons.place,
    label: _drawerPlaces,
    accent: ZadSectionAccent.rose,
    group: _drawerGroupZad,
  ),
  ZadDrawerEntry(
    id: 'notifications',
    icon: Icons.notifications,
    label: _drawerNotifications,
    accent: ZadSectionAccent.blue,
    group: _drawerGroupZad,
  ),
  ZadDrawerEntry(
    id: 'premium',
    icon: Icons.star_rounded,
    label: _drawerPlans,
    accent: ZadSectionAccent.amber,
    group: _drawerGroupZad,
  ),
  ZadDrawerEntry(
    id: 'profile',
    icon: Icons.person,
    label: _drawerAccount,
    group: _drawerGroupZad,
  ),
  ZadDrawerEntry(
    id: 'settings',
    icon: Icons.settings,
    label: _drawerSettings,
    group: _drawerGroupZad,
  ),
];

/// `ZadDrawerContent`, redrawn 2026-10-13 (owner: «كئيبة»): the companion
/// greeting on a green card at the top, the rows under coloured headings
/// with each section's own tile colour, and the rows sliding in one after
/// another as the drawer opens. The profile row stays at the foot.
class ZadDrawer extends StatefulWidget {
  /// Creates the drawer.
  const new({
    required this.current,
    required this.entries,
    required this.onNavigate,
    required this.onProfile,
    this.userName,
    this.avatarUrl,
    super.key,
  });

  /// The route showing, lit in the list.
  final String? current;

  /// The rows shown straight away.
  final List<ZadDrawerEntry> entries;

  /// A row was tapped.
  final ValueChanged<String> onNavigate;

  /// The profile row.
  final VoidCallback onProfile;

  /// The name at the foot.
  final String? userName;

  /// The picture at the foot.
  final String? avatarUrl;

  @override
  State<ZadDrawer> createState() => _ZadDrawerState();
}

class _ZadDrawerState extends State<ZadDrawer>
    with SingleTickerProviderStateMixin {
  static const Color _rule = Color(0x0F000000);

  // The drawer is built when it opens, so the cascade plays on every open.
  late final AnimationController _enter = AnimationController(
    vsync: this,
    duration: ZadDuration.settle + ZadDuration.enter,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _enter.value = 1;
    } else if (!_enter.isAnimating && _enter.value == 0) {
      _enter.forward();
    }
  }

  @override
  void dispose() {
    _enter.dispose();
    super.dispose();
  }

  /// Row [i] of [n] slides in from the start edge, a beat after the one
  /// above it.
  Widget _staggered(int i, int n, Widget child) {
    final start = (i / math.max(1, n)) * 0.45;
    final curve = CurvedAnimation(
      parent: _enter,
      curve: Interval(
        start,
        math.min(1, start + 0.55),
        curve: ZadCurves.standard,
      ),
    );
    return AnimatedBuilder(
      animation: curve,
      child: child,
      builder: (context, child) {
        final t = curve.value;
        final dir = Directionality.of(context) == TextDirection.rtl ? 1 : -1;
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(dir * 24 * (1 - t), 0),
            child: child,
          ),
        );
      },
    );
  }

  /// [entries] as rows under their headings, from cascade position [first]
  /// of [n].
  List<Widget> _rowsOf(
    BuildContext context,
    List<ZadDrawerEntry> entries,
    int first,
    int n, {
    required bool startsList,
  }) {
    final rows = <Widget>[];
    var index = first;
    String? group;
    for (final e in entries) {
      final heading = e.group?.call(context.l10n);
      if (heading != null && heading != group) {
        group = heading;
        rows.add(
          _staggered(
            index,
            n,
            Padding(
              padding: EdgeInsetsDirectional.fromSTEB(
                ZadSpacing.md,
                rows.isEmpty && startsList ? ZadSpacing.xs : ZadSpacing.lg,
                ZadSpacing.md,
                ZadSpacing.xs,
              ),
              child: Text(
                heading,
                style: ZadType.labelMedium.copyWith(
                  color: _textTertiary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        );
      }
      rows.add(
        _staggered(
          index,
          n,
          _DrawerRow(
            entry: e,
            active: widget.current == e.id,
            onTap: () => widget.onNavigate(e.id),
          ),
        ),
      );
      index++;
    }
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.entries.length + 1;
    final rows = _rowsOf(context, widget.entries, 0, n, startsList: true);
    return Drawer(
      width: MediaQuery.sizeOf(context).width * 0.8,
      backgroundColor: ZadColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadiusDirectional.horizontal(
          end: Radius.circular(ZadRadii.sheet),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: <Widget>[
          _CompanionHeader(
            userName: widget.userName,
            enter: _enter,
            onOpen: () => widget.onNavigate('companion'),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                ZadSpacing.sm,
                ZadSpacing.sm,
                ZadSpacing.sm,
                ZadSpacing.lg,
              ),
              children: rows,
            ),
          ),
          const Divider(height: 1, thickness: 1, color: _rule),
          InkWell(
            onTap: widget.onProfile,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.all(ZadSpacing.lg),
                child: Row(
                  children: <Widget>[
                    IgnorePointer(
                      child: _Avatar(
                        url: widget.avatarUrl,
                        onTap: widget.onProfile,
                        initial:
                            (widget.userName == null ||
                                widget.userName!.isEmpty)
                            ? 'Z'
                            : widget.userName!.characters.first.toUpperCase(),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            widget.userName ?? context.l10n.shellZadUser,
                            style: ZadType.titleSmall.copyWith(
                              fontWeight: FontWeight.w700,
                              color: kShellTextPrimary,
                            ),
                          ),
                          Text(
                            context.l10n.shellOpenProfile,
                            style: ZadType.labelSmall.copyWith(
                              color: _textTertiary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(ZadIcons.rowChevron, size: 20, color: _textTertiary),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The top of the drawer: the customer's own companion, alive, on the green
/// card, with a hello and where it stands. A tap opens its studio.
class _CompanionHeader extends ConsumerWidget {
  const new({
    required this.userName,
    required this.enter,
    required this.onOpen,
  });

  final String? userName;
  final Animation<double> enter;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(companionProvider).value;
    final look = ref.watch(companionLookProvider);
    final name = (userName == null || userName!.trim().isEmpty)
        ? null
        : userName!.trim().split(' ').first;
    final pop = CurvedAnimation(parent: enter, curve: ZadCurves.springy);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onOpen,
        child: Ink(
          decoration: const BoxDecoration(gradient: ZadColors.hero),
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                ZadSpacing.lg,
                ZadSpacing.lg,
                ZadSpacing.lg,
                ZadSpacing.lg,
              ),
              child: Row(
                children: <Widget>[
                  ScaleTransition(
                    scale: pop,
                    child: Container(
                      width: 76,
                      height: 76,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.12),
                      ),
                      child: Center(child: CompanionOrb(size: 72, look: look)),
                    ),
                  ),
                  const SizedBox(width: ZadSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          name == null
                              ? context.l10n.shellHello
                              : context.l10n.shellHelloName(name),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: ZadType.titleMedium.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: ZadSpacing.xs),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: ZadSpacing.sm,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(ZadRadii.pill),
                          ),
                          child: Text(
                            status == null
                                ? context.l10n.drawerCompanion
                                : context.l10n.shellCompanionTag(
                                    companionName(context.l10n, status.persona),
                                    status.level,
                                  ),
                            style: ZadType.labelMedium.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (status != null) ...<Widget>[
                          const SizedBox(height: ZadSpacing.sm),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(ZadRadii.pill),
                            child: LinearProgressIndicator(
                              minHeight: 5,
                              value: status.levelNeed <= 0
                                  ? 0
                                  : (status.levelXp / status.levelNeed).clamp(
                                      0.0,
                                      1.0,
                                    ),
                              backgroundColor: Colors.white.withValues(
                                alpha: 0.18,
                              ),
                              valueColor: const AlwaysStoppedAnimation<Color>(
                                ZadColors.mintGlow,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const Icon(ZadIcons.rowChevron, color: Colors.white70),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The coloured drawing of a drawer row: the section's own, else one that
/// fits the id; null keeps the Material icon.
ZadIconArt? _drawerArt(String id) {
  for (final s in zadSections) {
    if (s.id == id) {
      final art = sectionArtOf(s);
      if (art != null) return art;
    }
  }
  return switch (id) {
    'home' => ZadIconArt.house,
    'subscriptions' => ZadIconArt.repeat,
    'receipt' => ZadIconArt.camera,
    'family_chat' => ZadIconArt.chat,
    'settings' => ZadIconArt.gear,
    'emergency' => ZadIconArt.sos,
    _ => null,
  };
}

class _DrawerRow extends StatelessWidget {
  const new({required this.entry, required this.active, required this.onTap});

  final ZadDrawerEntry entry;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final art = _drawerArt(entry.id);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Material(
        color: active
            ? entry.accent.withValues(alpha: 0.10)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(ZadRadii.chip),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: ZadSpacing.sm,
                vertical: 6,
              ),
              child: Row(
                children: <Widget>[
                  if (art != null)
                    ZadWorldTile(
                      color: entry.accent,
                      size: 40,
                      child: ZadArt.icon(art, size: 28),
                    )
                  else
                    AnimatedContainer(
                      duration: ZadDuration.quick,
                      width: 40,
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: active
                            ? entry.accent
                            : entry.accent.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(ZadRadii.chip),
                      ),
                      child: Icon(
                        entry.icon,
                        size: 19,
                        color: active ? Colors.white : entry.accent,
                      ),
                    ),
                  const SizedBox(width: ZadSpacing.md),
                  Expanded(
                    child: Text(
                      entry.label(context.l10n),
                      style: ZadType.titleSmall.copyWith(
                        fontSize: 14.5,
                        fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                        color: active ? entry.accent : kShellTextPrimary,
                      ),
                    ),
                  ),
                  if (active)
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: entry.accent,
                        shape: BoxShape.circle,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
