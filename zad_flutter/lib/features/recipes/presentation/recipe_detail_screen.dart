/// Kotlin's `RecipeDetailDialog`, now a full page: the full recipe, with a
/// 200dp header with the dish photo (or its glyph on the brand gradient), the
/// ingredients as a checklist, the numbered steps, and the footer's close
/// and «ضيف الناقص لقايمة التسوق» (the ingredients not ticked, or all of
/// them when none are).
///
/// A recipe the chef card already carries steps for shows at once; any other
/// asks `recipe_details` with the pantry, gives up after 12s, and falls back
/// to Kotlin's generic method rather than a spinner that never ends.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/components/zad_network_image.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/recipes/application/dish_photo_provider.dart';
import 'package:zad/features/recipes/application/recipes_controller.dart';
import 'package:zad/features/recipes/domain/dish_photo.dart';
import 'package:zad/features/recipes/domain/recipe.dart';
import 'package:zad/features/recipes/presentation/chef_missing_chips.dart';
import 'package:zad/features/recipes/presentation/chef_secret_chest.dart';
import 'package:zad/features/recipes/presentation/cook_along.dart';
import 'package:zad/features/recipes/presentation/cooked_sheet.dart';
import 'package:zad/features/recipes/presentation/recipes_view.dart';
import 'package:zad/shared/ads/presentation/ai_wait_ad.dart';
import 'package:zad/shared/ads/presentation/inline_ad.dart';
import 'package:zad/shared/affiliate/data/affiliate_repository.dart';
import 'package:zad/shared/budget/application/budget_controller.dart';
import 'package:zad/shared/chat/application/chat_controller.dart';
import 'package:zad/shared/inventory/application/pantry_controller.dart';
import 'package:zad/shared/inventory/application/shopping_controller.dart';
import 'package:zad/shared/inventory/domain/quantity.dart';
import 'package:zad/shared/navigation/zad_slots.dart';
import 'package:zad/shared/worlds/art/art.dart';
import 'package:zad/shared/worlds/world_card.dart';

/// Opens the full recipe as a page of its own (owner, 2026-12-06: no popup,
/// no dialog over a sheet).
Future<void> showRecipeDetail(BuildContext context, Recipe recipe) =>
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => RecipeDetailPage(recipe: recipe)),
    );

/// A recipe's three sections.
typedef RecipeParts = ({
  List<String> ingredients,
  List<String> steps,
  List<String> secrets,
});

final RegExp _numbered = RegExp(r'^\d+[.)\-]+\s*');

/// Kotlin's `parseRecipeContent`: sections by their Arabic headings, bullets
/// and numbers stripped; everything as steps when no heading is found.
@visibleForTesting
// l10n: data-begin
RecipeParts parseRecipeContent(String text) {
  final lines = text.split('\n');
  final ingredients = <String>[];
  final steps = <String>[];
  final secrets = <String>[];
  var section = '';
  for (final line in lines) {
    final t = line.trim();
    // A heading is a short line: a full step can say «التحضير» too.
    final isHeading = t.length <= 24;
    if (isHeading && t.contains('المقادير')) {
      section = 'ingredients';
      continue;
    }
    if (isHeading && (t.contains('الطريقة') || t.contains('التحضير'))) {
      section = 'steps';
      continue;
    }
    if (isHeading && t.contains('أسرار')) {
      section = 'secrets';
      continue;
    }
    if (t.isEmpty) continue;
    if (section == 'secrets') {
      final c = t.replaceFirst(RegExp(r'^[-•*·]\s*'), '').trim();
      if (c.isNotEmpty) secrets.add(c.replaceFirst(_numbered, ''));
      continue;
    }
    if (section == 'ingredients') {
      var c = t;
      for (final p in const <String>['- ', '• ', '* ', '· ']) {
        if (c.startsWith(p)) c = c.substring(p.length);
      }
      c = c.trim();
      if (c.isNotEmpty && !c.startsWith('#')) ingredients.add(c);
    } else if (section == 'steps') {
      final c = t.replaceFirst(_numbered, '').trim();
      if (c.isNotEmpty && !c.startsWith('#')) steps.add(c);
    }
  }
  if (ingredients.isEmpty && steps.isEmpty) {
    return (
      ingredients: const <String>[],
      steps: <String>[
        for (final line in lines)
          if (line.trim().isNotEmpty && !line.trim().startsWith('#'))
            line.trim().replaceFirst(_numbered, '').trim(),
      ].where((s) => s.isNotEmpty).toList(),
      secrets: const <String>[],
    );
  }
  return (ingredients: ingredients, steps: steps, secrets: secrets);
}

// l10n: data-end

/// Kotlin's `recipeTextFromKnown`: the card's own steps in the parser's
/// shape, so no network call is needed to show them.
// l10n: data-begin
String? _knownText(Recipe r) {
  if (r.steps.isEmpty) return null;
  final ingredients = <String>[...r.used, ...r.missing];
  final b = StringBuffer();
  if (ingredients.isNotEmpty) {
    b.writeln('المقادير:');
    for (final i in ingredients) {
      b.writeln('• $i');
    }
    b.writeln();
  }
  b.writeln('طريقة التحضير:');
  for (final (i, s) in r.steps.indexed) {
    b.writeln('${i + 1}. $s');
  }
  return b.toString().trim();
}
// l10n: data-end

/// The recipe page: everything about the dish, in order, on entry.
class RecipeDetailPage extends ConsumerStatefulWidget {
  /// Creates the page.
  const new({required this.recipe, super.key});

  /// The recipe.
  final Recipe recipe;

  @override
  ConsumerState<RecipeDetailPage> createState() => _RecipeDetailState();
}

class _RecipeDetailState extends ConsumerState<RecipeDetailPage> {
  bool _loading = true;
  String _text = '';
  String? _error;
  int _retry = 0;
  bool _full = false;
  // Counts recipes the model wrote (not the saved text), so each gets a
  // fresh ad (owner, 11/11: one ad per AI request).
  int _aiAnswers = 0;
  final Set<int> _checked = <int>{};
  bool _cookAlong = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final known = _knownText(widget.recipe);
    if (known != null && _retry == 0 && !_full) {
      setState(() {
        _text = known;
        _loading = false;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    final pantry = ref
        .read(pantryControllerProvider)
        .items
        .where((i) => i.quantity > 0)
        .map((i) => '${i.itemName} (${formatQuantity(i.quantity)})')
        .join(', ');
    String text;
    try {
      final client = ref.read(supabaseClientProvider);
      final response = await client.functions
          .invoke(
            'zad-core-intelligence',
            body: <String, dynamic>{
              'action': 'recipe_details',
              'user_id': client.auth.currentUser?.id,
              'payload': <String, dynamic>{
                'recipe_name': widget.recipe.name,
                'inventory': pantry.isEmpty
                    ? 'لا يوجد مخزون حاليا' // l10n: data
                    : pantry,
              },
            },
          )
          .timeout(const Duration(seconds: 30));
      final data = response.data;
      final t = data is Map ? data['text'] : null;
      // An empty answer or a slow one is said as such. Kotlin's template
      // («٢٥ دقيقة تقريباً», «المكونات الأساسية المتوفرة») read as the real
      // recipe of any dish, with nothing real in it (removed 2026-09-29).
      if (t is! String || t.trim().isEmpty) {
        if (!mounted) return;
        setState(() {
          _error = context.l10n.chefDetailEmpty;
          _loading = false;
        });
        return;
      }
      text = t;
    } on TimeoutException {
      if (!mounted) return;
      setState(() {
        _error = context.l10n.chefDetailSlow;
        _loading = false;
      });
      return;
    } on Object {
      if (!mounted) return;
      setState(() {
        _error = context.l10n.chefDetailFailed;
        _loading = false;
      });
      return;
    }
    if (!mounted) return;
    setState(() {
      _text = text;
      _loading = false;
      _aiAnswers++;
    });
  }

  /// The chef answers in the one chat, about this dish (owner, 2026-11-09).
  void _askChef() {
    final navigator = Navigator.of(context);
    ref
        .read(chatPrefillProvider.notifier)
        .offer(context.l10n.chefAskPrefill(widget.recipe.name));
    // Pushed over the recipe, so back returns to the dish.
    navigator.push<void>(
      MaterialPageRoute<void>(builder: (_) => ZadSlots.chatScreen()),
    );
  }

  Future<void> _addToShopping(List<String> ingredients) async {
    final unticked = <String>[
      for (final (i, name) in ingredients.indexed)
        if (!_checked.contains(i)) name,
    ];
    final toAdd = unticked.isEmpty ? ingredients : unticked;
    final shopping = ref.read(shoppingControllerProvider.notifier);
    for (final name in toAdd) {
      await shopping.add(name);
    }
    unawaited(HapticFeedback.lightImpact());
    if (!mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final l = context.l10n;
    messenger?.showSnackBar(
      SnackBar(content: Text(l.chefAddedMany(toAdd.length))),
    );
  }

  Future<void> _cooked(List<String> ingredients) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final l = context.l10n;
    final taken = await showCookedSheet(context, ref, ingredients);
    if (mounted && _cookAlong) setState(() => _cookAlong = false);
    if (taken > 0) {
      messenger?.showSnackBar(SnackBar(content: Text(l.cookDoneSnack(taken))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final parsed = _text.isEmpty
        ? (
            ingredients: const <String>[],
            steps: const <String>[],
            secrets: const <String>[],
          )
        : parseRecipeContent(_text);
    final l = context.l10n;
    final source = widget.recipe.sourceUrl;
    final controller = ref.read(recipesControllerProvider.notifier);
    // Rebuilt when the list or the pantry changes, so the button counts what
    // is still left to add and disappears once it is all on the list.
    ref
      ..watch(shoppingControllerProvider.select((v) => v.items))
      ..watch(pantryControllerProvider.select((v) => v.items));
    final toBuy = controller.toBuy(widget.recipe);
    final currency = ref.watch(
      budgetControllerProvider.select((v) => v.snapshot?.currency ?? ''),
    );
    final cooking = _cookAlong && !_loading && parsed.steps.isNotEmpty;
    return Scaffold(
      backgroundColor: ZadWorldColors.tint(ZadWorldColors.chef),
      appBar: AppBar(
        backgroundColor: ZadWorldColors.tint(ZadWorldColors.chef),
        scrolledUnderElevation: 0,
        title: Text(
          widget.recipe.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: ZadType.titleMedium,
        ),
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: <Widget>[
            _Header(recipe: widget.recipe, compact: cooking),
            Expanded(
              child: _loading
                  ? Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        const SizedBox.square(
                          dimension: 48,
                          child: CircularProgressIndicator(
                            strokeWidth: 4,
                            color: ZadWorldColors.chef,
                          ),
                        ),
                        const SizedBox(height: 20),
                        Text(
                          l.chefDetailLoading,
                          style: ZadType.bodyLarge.copyWith(
                            color: ZadColors.inkMuted,
                          ),
                        ),
                        const SizedBox(height: ZadSpacing.lg),
                        // One ad while the chef works (owner 15/11).
                        const Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: ZadSpacing.gutter,
                          ),
                          child: ZadAiWaitAd(),
                        ),
                      ],
                    )
                  : _error != null
                  ? Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Icon(
                          ZadIcons.failed,
                          size: 40,
                          color: ZadColors.terracottaRust,
                        ),
                        const SizedBox(height: ZadSpacing.md),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: ZadSpacing.xl,
                          ),
                          child: Text(
                            _error!,
                            textAlign: TextAlign.center,
                            style: ZadType.bodyLarge.copyWith(
                              color: ZadColors.terracottaRust,
                            ),
                          ),
                        ),
                        const SizedBox(height: ZadSpacing.lg),
                        OutlinedButton.icon(
                          onPressed: () {
                            _retry++;
                            unawaited(_load());
                          },
                          icon: const Icon(ZadIcons.retry, size: 16),
                          label: Text(l.chefDetailRetry),
                        ),
                      ],
                    )
                  : cooking
                  ? CookAlongView(
                      recipeName: widget.recipe.name,
                      sourceUrl: widget.recipe.sourceUrl,
                      ingredients: parsed.ingredients,
                      steps: parsed.steps,
                      onExit: () => setState(() => _cookAlong = false),
                      onFinish: () => unawaited(_cooked(parsed.ingredients)),
                    )
                  : ListView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: ZadSpacing.lg,
                        vertical: ZadSpacing.md,
                      ),
                      children: <Widget>[
                        _Overview(
                          recipe: widget.recipe,
                          currency: currency,
                          toBuyCount: toBuy.length,
                          onAddMissing: () =>
                              unawaited(_addMissing(controller)),
                        ),
                        const SizedBox(height: ZadSpacing.lg),
                        if (parsed.steps.isNotEmpty) ...<Widget>[
                          FilledButton.icon(
                            onPressed: () => setState(() => _cookAlong = true),
                            icon: const Icon(
                              Icons.play_arrow_rounded,
                              size: 22,
                            ),
                            label: Text(
                              l.chefCookStart,
                              style: ZadType.labelLarge.copyWith(
                                color: Colors.white,
                              ),
                            ),
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 52),
                              backgroundColor: ZadWorldColors.chef,
                            ),
                          ),
                          const SizedBox(height: ZadSpacing.md),
                        ],
                        if (!_full &&
                            widget.recipe.steps.isNotEmpty) ...<Widget>[
                          FilledButton.tonalIcon(
                            onPressed: () {
                              _full = true;
                              // Ticks are positions in the old list.
                              _checked.clear();
                              unawaited(_load());
                            },
                            icon: const Icon(Icons.auto_awesome, size: 18),
                            label: Text(l.chefFullRecipe),
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 48),
                              foregroundColor: ZadWorldColors.chef,
                              backgroundColor: ZadWorldColors.chef.withValues(
                                alpha: 0.12,
                              ),
                            ),
                          ),
                          const SizedBox(height: ZadSpacing.md),
                        ],
                        if (widget.recipe.chefSecret
                            case final secret?) ...<Widget>[
                          ChefSecretChest(secret),
                          const SizedBox(height: ZadSpacing.md),
                        ],
                        if (parsed.ingredients.isNotEmpty)
                          _Section(
                            title: l.chefDetailIngredients,
                            art: ZadIconArt.jar,
                            children: <Widget>[
                              for (final (i, item)
                                  in parsed.ingredients.indexed)
                                CheckboxListTile(
                                  dense: true,
                                  activeColor: ZadWorldColors.chef,
                                  contentPadding: EdgeInsets.zero,
                                  controlAffinity:
                                      ListTileControlAffinity.leading,
                                  value: _checked.contains(i),
                                  onChanged: (v) => setState(
                                    () => (v ?? false)
                                        ? _checked.add(i)
                                        : _checked.remove(i),
                                  ),
                                  title: Text(
                                    item,
                                    style: ZadType.bodyMedium.copyWith(
                                      color: _checked.contains(i)
                                          ? ZadColors.inkMuted
                                          : ZadColors.ink,
                                      decoration: _checked.contains(i)
                                          ? TextDecoration.lineThrough
                                          : null,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        if (parsed.steps.isNotEmpty) ...<Widget>[
                          const SizedBox(height: ZadSpacing.lg),
                          _Section(
                            title: l.chefDetailSteps,
                            art: ZadIconArt.pot,
                            children: <Widget>[
                              for (final (i, step) in parsed.steps.indexed)
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: ZadSpacing.xs,
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Container(
                                        width: 26,
                                        height: 26,
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: ZadWorldColors.chef.withValues(
                                            alpha: 0.12,
                                          ),
                                        ),
                                        child: Text(
                                          '${i + 1}',
                                          style: ZadType.labelSmall.copyWith(
                                            fontWeight: FontWeight.w700,
                                            color: ZadWorldColors.chef,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Padding(
                                          padding: const EdgeInsets.only(
                                            top: 2,
                                          ),
                                          child: Text(
                                            step,
                                            style: ZadType.bodyMedium.copyWith(
                                              height: 1.7,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ],
                        if (parsed.secrets.isNotEmpty) ...<Widget>[
                          const SizedBox(height: ZadSpacing.lg),
                          _Section(
                            title: l.chefSecrets,
                            art: ZadIconArt.star,
                            children: <Widget>[
                              for (final secret in parsed.secrets)
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: ZadSpacing.xs,
                                  ),
                                  child: Text(
                                    secret,
                                    style: ZadType.bodyMedium.copyWith(
                                      height: 1.7,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                        if (_aiAnswers > 0)
                          ZadInlineAd(key: ValueKey<int>(_aiAnswers)),
                        const SizedBox(height: ZadSpacing.lg),
                        if (source != null)
                          OutlinedButton.icon(
                            onPressed: () => unawaited(
                              openAmazonLink(
                                source,
                                ref: ref,
                                sourceScreen: 'recipe_source',
                              ),
                            ),
                            icon: const Icon(
                              Icons.play_circle_outline,
                              size: 18,
                            ),
                            label: Text(
                              widget.recipe.sourceHandle == null
                                  ? l.chefSourceLink
                                  : l.chefSourceHandle(
                                      widget.recipe.sourceHandle!,
                                    ),
                            ),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 48),
                              foregroundColor: ZadWorldColors.chef,
                            ),
                          ),
                        const SizedBox(height: ZadSpacing.sm),
                        OutlinedButton.icon(
                          onPressed: _askChef,
                          icon: const Icon(Icons.chat_bubble_outline, size: 18),
                          label: Text(l.chefAsk),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 48),
                            foregroundColor: ZadWorldColors.chef,
                          ),
                        ),
                        const SizedBox(height: ZadSpacing.lg),
                        RecipeRatingRow(recipe: widget.recipe),
                      ],
                    ),
            ),
            // The ✕ on the photo closes it; a second close button only squeezed
            // this one until its word vanished (seen on a phone, 2026-11-09).
            if (parsed.ingredients.isNotEmpty && !cooking)
              DecoratedBox(
                decoration: BoxDecoration(
                  color: ZadColors.surface,
                  border: const Border(
                    top: BorderSide(color: ZadColors.hairline),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: ZadSpacing.lg,
                    vertical: ZadSpacing.md,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      // «من أمازون» per missing ingredient (owner, 2026-11-15);
                      // scrolls past ~two rows so the footer never eats it.
                      if (widget.recipe.missing.isNotEmpty) ...<Widget>[
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxHeight: 140),
                          child: SingleChildScrollView(
                            child: ChefMissingChips(
                              names: widget.recipe.missing,
                            ),
                          ),
                        ),
                        const SizedBox(height: ZadSpacing.sm),
                      ],
                      Row(
                        children: <Widget>[
                          // The primary action, in the thumb zone. ZAD_PLAN
                          // 10.1                           // slice 4c: what the dish used comes off the pantry,
                          // after the customer checks the amounts.
                          Expanded(
                            flex: 2,
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: ZadWorldColors.chef,
                                minimumSize: const Size(0, 48),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(
                                    ZadRadii.chip,
                                  ),
                                ),
                              ),
                              onPressed: () =>
                                  unawaited(_cooked(parsed.ingredients)),
                              icon: const Icon(
                                Icons.soup_kitchen_outlined,
                                size: 18,
                              ),
                              label: Text(
                                l.cookDone,
                                style: ZadType.labelLarge,
                              ),
                            ),
                          ),
                          const SizedBox(width: ZadSpacing.sm),
                          Expanded(
                            flex: 3,
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: ZadWorldColors.chef,
                                minimumSize: const Size(0, 48),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(
                                    ZadRadii.chip,
                                  ),
                                ),
                              ),
                              onPressed: () =>
                                  unawaited(_addToShopping(parsed.ingredients)),
                              icon: const Icon(ZadIcons.shopping, size: 18),
                              label: Text(
                                l.chefDetailAddToShopping,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: ZadType.labelLarge,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _addMissing(RecipesController controller) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final l = context.l10n;
    final added = await controller.addMissingToList(widget.recipe);
    // Not awaited: the message must not wait on a vibration motor.
    unawaited(HapticFeedback.lightImpact());
    messenger?.showSnackBar(
      SnackBar(
        content: Text(added == 1 ? l.chefAddedOne : l.chefAddedMany(added)),
      ),
    );
  }
}

/// What the dish is at a glance: time and cost, how complete it is against
/// the pantry, what is already there, the deals, the creator's link and the
/// one button that puts what is missing on the list.
class _Overview extends ConsumerWidget {
  const new({
    required this.recipe,
    required this.currency,
    required this.toBuyCount,
    required this.onAddMissing,
  });

  final Recipe recipe;
  final String currency;
  final int toBuyCount;
  final VoidCallback onAddMissing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final meta = recipeMeta(context, recipe, currency);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                meta,
                style: ZadType.labelMedium.copyWith(color: ZadColors.inkMuted),
              ),
            ),
            RecipeCompleteness(recipe: recipe),
          ],
        ),
        if (recipe.used.isNotEmpty) ...<Widget>[
          const SizedBox(height: ZadSpacing.md),
          ChefHaveChips(names: recipe.used),
        ],
        if (recipe.deals.isNotEmpty) ...<Widget>[
          const SizedBox(height: ZadSpacing.md),
          Text(l.recipesOnDeal, style: ZadType.titleSmall),
          for (final d in recipe.deals)
            InkWell(
              onTap: d.url == null
                  ? null
                  : () => unawaited(
                      openAmazonLink(
                        d.url!,
                        ref: ref,
                        sourceScreen: 'recipe_deal',
                        term: d.item,
                      ),
                    ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    '${d.item} · ${d.store} · '
                    '${d.price % 1 == 0 ? d.price.toInt() : d.price} '
                    '${d.currency}',
                    style: ZadType.bodySmall,
                  ),
                ),
              ),
            ),
        ],
        if (toBuyCount > 0) ...<Widget>[
          const SizedBox(height: ZadSpacing.md),
          FilledButton.icon(
            onPressed: onAddMissing,
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 48),
              backgroundColor: ZadWorldColors.chef,
            ),
            icon: const Icon(ZadIcons.shopping),
            label: Text(l.chefAddMissing(toBuyCount)),
          ),
        ] else if (recipe.missing.isNotEmpty) ...<Widget>[
          const SizedBox(height: ZadSpacing.md),
          Text(
            l.chefNothingToAdd,
            style: ZadType.bodySmall.copyWith(color: ZadColors.inkMuted),
          ),
        ],
      ],
    );
  }
}

class _Header extends ConsumerWidget {
  const new({required this.recipe, this.compact = false});

  final Recipe recipe;

  /// Shorter, while cooking along.
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The shared Pexels photo with its credit; while it loads, or when there
    // is none, the recipe's own picture, then the dish glyph.
    final photo = ref.watch(dishPhotoProvider(recipe.name)).value;
    final glyph = DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: <Color>[ZadWorldColors.chef, Color(0xFFFF9A5C)],
        ),
      ),
      child: Center(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(ZadRadii.cardLarge),
          ),
          child: Padding(
            padding: EdgeInsets.all(compact ? ZadSpacing.sm : ZadSpacing.md),
            child: dishArt(recipe.name, compact ? 40 : 84),
          ),
        ),
      ),
    );
    final url = photo?.url ?? recipe.imageUrl ?? recipe.thumbUrl;
    final image = SizedBox(
      height: compact ? 96 : 200,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          if (url == null)
            glyph
          else
            ZadNetworkImage(url, fit: BoxFit.cover, fallback: glyph),
          if (url != null)
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: <double>[0.4, 1],
                  colors: <Color>[Colors.transparent, Color(0x80000000)],
                ),
              ),
            ),
          PositionedDirectional(
            bottom: ZadSpacing.lg,
            start: ZadSpacing.lg,
            end: ZadSpacing.lg,
            child: Text(
              recipe.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: ZadType.titleLarge.copyWith(
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
    if (photo == null) return image;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        image,
        _PhotoCredit(photo: photo, compact: compact),
      ],
    );
  }
}

/// «Photo by X on Pexels», linked to the photo's page (Pexels' attribution
/// rule). While cooking the line is plain text to keep the header short.
class _PhotoCredit extends StatelessWidget {
  const new({required this.photo, required this.compact});

  final DishPhoto photo;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final text = Text(
      context.l10n.chefPhotoCredit(photo.photographer),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: ZadType.bodySmall.copyWith(color: ZadColors.inkMuted),
    );
    final padded = Padding(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: ZadSpacing.lg,
        vertical: ZadSpacing.xs,
      ),
      child: Align(alignment: AlignmentDirectional.centerStart, child: text),
    );
    if (compact) return padded;
    return InkWell(
      onTap: () => unawaited(
        launchUrl(
          Uri.parse(photo.photoUrl),
          mode: LaunchMode.externalApplication,
        ),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: padded,
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const new({required this.title, required this.art, required this.children});

  final String title;
  final ZadIconArt art;
  final List<Widget> children;

  @override
  // The ingredients are CheckboxListTiles, and a ListTile's ink needs a
  // Material above this box's colour: without one, debug builds threw
  // "ListTile background color or ink splashes may be invisible" for every
  // recipe with ingredients — a red error in place of the list.
  Widget build(BuildContext context) => ZadWorldCard(
    child: Material(
      type: MaterialType.transparency,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              ZadArt.icon(art, size: 28),
              const SizedBox(width: ZadSpacing.sm),
              Expanded(
                child: Text(
                  title,
                  style: ZadType.titleMedium.copyWith(
                    fontWeight: FontWeight.w800,
                    color: ZadWorldColors.chef,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: ZadSpacing.md),
          ...children,
        ],
      ),
    ),
  );
}
