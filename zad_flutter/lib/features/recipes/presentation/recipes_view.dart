/// شيف زاد: what to cook from what is in the kitchen — the chef's world.
///
/// The section opens on the last answer and never asks on its own — the
/// button docked at the bottom does. It says when the pantry has changed
/// since, so an old answer is not mistaken for a current one.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/design/components/zad_card.dart';
import 'package:zad/core/design/components/zad_empty_state.dart';
import 'package:zad/core/design/foundation/squircle.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/design/tokens/zad_world_colors.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/recipes/application/chef_picks_providers.dart';
import 'package:zad/features/recipes/application/recipes_controller.dart';
import 'package:zad/features/recipes/domain/recipe.dart';
import 'package:zad/features/recipes/presentation/chef_dish_plate.dart';
import 'package:zad/features/recipes/presentation/chef_journey_strip.dart';
import 'package:zad/features/recipes/presentation/chef_picks_row.dart';
import 'package:zad/features/recipes/presentation/chef_world_scene.dart';
import 'package:zad/features/recipes/presentation/recipe_detail_screen.dart';
import 'package:zad/shared/ads/presentation/ai_wait_ad.dart';
import 'package:zad/shared/ads/presentation/inline_ad.dart';
import 'package:zad/shared/ads/presentation/native_ad.dart';
import 'package:zad/shared/budget/application/budget_controller.dart';
import 'package:zad/shared/inventory/application/pantry_controller.dart';
import 'package:zad/shared/navigation/zad_screens.dart';
import 'package:zad/shared/orb/domain/companion_state.dart';
import 'package:zad/shared/worlds/art/art.dart';
import 'package:zad/shared/worlds/world_card.dart';
import 'package:zad/shared/worlds/world_scaffold.dart';
import 'package:zad/shared/worlds/zad_world.dart';

/// How much of the page's width the kitchen scene takes.
const double kChefStageFactor = 0.65;

/// The recipes section.
class RecipesView extends ConsumerWidget {
  /// Creates the section.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final view = ref.watch(recipesControllerProvider);
    final pantry = ref.watch(pantryControllerProvider.select((v) => v.items));
    final stocked = stockedPantry(pantry);
    final hasStock = stocked.isNotEmpty;
    final suggestions = view.suggestions;
    final isStale =
        suggestions != null &&
        suggestions.pantrySignature != pantrySignature(pantry);
    final controller = ref.read(recipesControllerProvider.notifier);
    final picks = ref.watch(chefPicksProvider);

    final stateLine = view.isAsking
        ? l.chefStateThinking
        : !hasStock
        ? l.chefStateEmpty
        : suggestions == null
        ? l.chefStateReady
        : l.chefWorldState(
            suggestions.recipes.length,
            suggestions.recipes.where((r) => r.fromInventory).length,
          );

    return ZadWorldScaffold(
      world: ZadWorld.chef,
      sisters: true,
      // The chef is a page of its own: back shows when the route can pop.
      eyebrow: l.pantryWorldEyebrow(stocked.length),
      title: l.worldLabelChef,
      stateLine: stateLine,
      // The recipes lead the page; the kitchen is a small scene after them.
      stage: const SizedBox.shrink(),
      // The one action, docked in the thumb's reach — once there is
      // something to cook from; before that the empty state has the way in.
      dockHeight: hasStock ? 88 : 0,
      overlay: hasStock
          ? Positioned(
              left: ZadSpacing.gutter,
              right: ZadSpacing.gutter,
              bottom: ZadSpacing.md,
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: view.isAsking
                          ? null
                          : () => unawaited(
                              controller.ask(fresh: suggestions != null),
                            ),
                      style: FilledButton.styleFrom(
                        backgroundColor: ZadWorldColors.chef,
                        minimumSize: const Size(0, 48),
                      ),
                      icon: view.isAsking
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(ZadIcons.chef),
                      label: Text(
                        view.isAsking
                            ? l.chefAsking
                            : suggestions == null
                            ? l.chefAskCta
                            : l.chefAskAgain,
                      ),
                    ),
                  ),
                  const SizedBox(width: ZadSpacing.sm),
                  OutlinedButton(
                    onPressed: view.isAsking
                        ? null
                        : () => unawaited(
                            controller.ask(fresh: true, week: true),
                          ),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 48),
                      foregroundColor: ZadWorldColors.chef,
                      backgroundColor: Colors.white,
                    ),
                    child: Text(l.recipesWeekAction),
                  ),
                ],
              ),
            )
          : null,
      slivers: <Widget>[
        if (view.error != null)
          _Note(
            icon: ZadIcons.failed,
            color: ZadColors.terracottaRust,
            text: l.chefError,
          )
        else if (isStale && hasStock)
          _Note(
            icon: ZadIcons.inventory,
            color: ZadColors.mustardOchre,
            text: l.chefStale,
          ),
        // The chef is thinking: one ad while the customer waits (owner
        // 15/11). With an old answer it sits under the first recipes.
        if (view.isAsking && suggestions == null) _waitAd,
        if (suggestions == null)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              ZadSpacing.gutter,
              ZadSpacing.md,
              ZadSpacing.gutter,
              0,
            ),
            sliver: SliverToBoxAdapter(
              child: ZadWorldCard(
                child: hasStock
                    ? ZadEmptyState(
                        icon: ZadIcons.chef,
                        title: l.chefReadyTitle,
                        message: l.chefReadyBody,
                      )
                    // The way in, right here (emulator, 2026-11-10: two
                    // greyed buttons and nothing that led to the pantry).
                    : ZadEmptyState(
                        icon: ZadIcons.chef,
                        title: l.chefEmptyTitle,
                        message: l.chefEmptyBody,
                        action: FilledButton.icon(
                          onPressed: () =>
                              unawaited(ZadScreens.showAddPantrySheet(context)),
                          style: FilledButton.styleFrom(
                            backgroundColor: ZadWorldColors.chef,
                            minimumSize: const Size(0, 48),
                          ),
                          icon: const Icon(ZadIcons.add),
                          label: Text(l.recipesAddToPantry),
                        ),
                      ),
              ),
            ),
          )
        else ...<Widget>[
          if (suggestions.text case final text?)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                ZadSpacing.gutter,
                ZadSpacing.md,
                ZadSpacing.gutter,
                0,
              ),
              sliver: SliverToBoxAdapter(child: _ChefLine(text: text)),
            ),
          if (picks.isNotEmpty)
            SliverPadding(
              padding: const EdgeInsets.only(top: ZadSpacing.lg),
              sliver: SliverToBoxAdapter(
                child: ChefPicksRow(
                  picks: picks,
                  familySize: ref.watch(chefFamilySizeProvider),
                  onOpen: (r) => unawaited(showRecipeSheet(context, r)),
                  photoBuilder: (r) => _DishPhoto(recipe: r),
                ),
              ),
            ),
          if (view.isAsking) _waitAd,
          ..._group(
            l.recipesWeekGroup,
            suggestions.weekPlan,
            ads: !view.isAsking,
          ),
          ..._group(
            l.chefGroupPantry,
            suggestions.fromPantry,
            ads: !view.isAsking,
          ),
          ..._group(
            l.recipesTrendingGroup,
            suggestions.trending,
            ads: !view.isAsking,
          ),
          ..._group(
            l.chefGroupMore,
            suggestions.needShopping,
            ads: !view.isAsking,
          ),
        ],
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            ZadSpacing.gutter,
            ZadSpacing.lg,
            ZadSpacing.gutter,
            0,
          ),
          sliver: SliverToBoxAdapter(
            child: Column(
              children: <Widget>[
                FractionallySizedBox(
                  widthFactor: kChefStageFactor,
                  child: ChefKitchenStage(
                    cooking: view.isAsking,
                    mood: view.isAsking
                        ? CompanionState.focused
                        : !hasStock
                        ? CompanionState.hungry
                        : CompanionState.happy,
                  ),
                ),
                const SizedBox(height: ZadSpacing.md),
                ChefJourneyStrip(
                  stage: !hasStock
                      ? 0
                      : suggestions == null
                      ? 1
                      : 2,
                  readyNow: suggestions?.fromPantry.length ?? 0,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  static const Widget _waitAd = SliverPadding(
    padding: EdgeInsets.fromLTRB(
      ZadSpacing.gutter,
      ZadSpacing.md,
      ZadSpacing.gutter,
      0,
    ),
    sliver: SliverToBoxAdapter(child: ZadAiWaitAd()),
  );

  // [ads] is off while the chef works on a new ask: the waiting ad at the
  // top is the one ad then, never a second from the old list (owner 15/11).
  static List<Widget> _group(
    String title,
    List<Recipe> recipes, {
    required bool ads,
  }) {
    if (recipes.isEmpty) return const <Widget>[];
    return <Widget>[
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(
          ZadSpacing.gutter,
          ZadSpacing.lg,
          ZadSpacing.gutter,
          ZadSpacing.sm,
        ),
        sliver: SliverToBoxAdapter(
          child: Text(
            title,
            style: ZadType.titleSmall.copyWith(color: ZadWorldColors.chef),
          ),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: ZadSpacing.gutter),
        sliver: SliverList.separated(
          itemCount: recipes.length,
          // Between cards, never inside one (owner 11/11).
          separatorBuilder: (_, i) => ads && nativeAdAfter(i)
              ? const Column(
                  children: <Widget>[
                    SizedBox(height: ZadSpacing.sm),
                    ZadNativeAd(),
                    SizedBox(height: ZadSpacing.sm),
                  ],
                )
              : const SizedBox(height: ZadSpacing.sm),
          itemBuilder: (_, i) => _RecipeCard(
            key: ValueKey<String>('recipe-card-${recipes[i].name}'),
            recipe: recipes[i],
          ),
        ),
      ),
      // A reading page: one banner at its end, after the last card (10.3 e).
      if (ads && recipes.isNotEmpty)
        const SliverPadding(
          padding: EdgeInsets.symmetric(horizontal: ZadSpacing.gutter),
          sliver: SliverToBoxAdapter(child: ZadInlineAd()),
        ),
    ];
  }
}

class _Note extends StatelessWidget {
  const new({required this.icon, required this.color, required this.text});

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) => SliverPadding(
    padding: const EdgeInsets.fromLTRB(
      ZadSpacing.gutter,
      ZadSpacing.md,
      ZadSpacing.gutter,
      0,
    ),
    sliver: SliverToBoxAdapter(
      child: ZadWorldCard(
        child: Row(
          children: <Widget>[
            Icon(icon, size: 18, color: color),
            const SizedBox(width: ZadSpacing.md),
            Expanded(
              child: Text(
                text,
                style: ZadType.bodySmall.copyWith(color: ZadColors.slate),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _ChefLine extends StatelessWidget {
  const new({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => ZadWorldCard(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        ZadArt.icon(ZadIconArt.pot, size: 28),
        const SizedBox(width: ZadSpacing.md),
        Expanded(
          child: Text(
            text,
            style: ZadType.bodySmall.copyWith(color: ZadColors.slate),
          ),
        ),
      ],
    ),
  );
}

class _RecipeCard extends ConsumerWidget {
  const new({required this.recipe, super.key});

  final Recipe recipe;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currency = ref.watch(
      budgetControllerProvider.select((v) => v.snapshot?.currency ?? ''),
    );
    return ZadCard(
      onTap: () => unawaited(showRecipeSheet(context, recipe)),
      padding: EdgeInsets.zero,
      radius: ZadRadii.cardLarge,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // Picture first: the dish's photo, or its drawing on the chef's
          // gradient, with the one fact that decides dinner on top of it.
          ClipRRect(
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(ZadRadii.cardLarge),
            ),
            child: SizedBox(
              height: 132,
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  _DishPhoto(recipe: recipe),
                  PositionedDirectional(
                    top: ZadSpacing.sm,
                    start: ZadSpacing.sm,
                    child: RecipeCompleteness(recipe: recipe, onPhoto: true),
                  ),
                  if (recipe.day case final day?)
                    PositionedDirectional(
                      top: ZadSpacing.sm,
                      end: ZadSpacing.sm,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: ZadWorldColors.chef,
                          borderRadius: BorderRadius.circular(ZadRadii.chip),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: ZadSpacing.sm,
                            vertical: ZadSpacing.xs,
                          ),
                          child: Text(
                            context.l10n.recipesWeekDay(day),
                            style: ZadType.labelSmall.copyWith(
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(ZadSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  recipe.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: ZadType.titleSmall,
                ),
                const SizedBox(height: ZadSpacing.xs),
                Text(
                  recipeMeta(context, recipe, currency),
                  style: ZadType.labelSmall.copyWith(color: ZadColors.inkMuted),
                ),
                if (recipe.deals.isNotEmpty)
                  Text(
                    context.l10n.recipesOnDeal,
                    style: ZadType.labelSmall.copyWith(
                      color: ZadColors.green700,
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

/// The card's picture: see [ChefDishPicture].
class _DishPhoto extends StatelessWidget {
  const new({required this.recipe});

  final Recipe recipe;

  @override
  Widget build(BuildContext context) => ChefDishPicture(recipe: recipe);
}

/// "مكتملة" or "ناقصك ٢" — the one fact that decides whether it is dinner.
class RecipeCompleteness extends StatelessWidget {
  /// Creates the badge.
  const new({required this.recipe, this.onPhoto = false, super.key});

  /// The recipe.
  final Recipe recipe;

  /// Sits on a picture: a white plate under the tint so it stays readable.
  final bool onPhoto;

  @override
  Widget build(BuildContext context) {
    final complete = recipe.fromInventory;
    final color = complete ? ZadColors.green700 : ZadColors.mustardOchre;
    final l = context.l10n;
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: onPhoto ? Colors.white : color.withValues(alpha: 0.10),
        shape: zadSquircle(ZadRadii.chip),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: ZadSpacing.sm,
          vertical: ZadSpacing.xs,
        ),
        child: Text(
          complete ? l.chefComplete : l.chefMissingCount(recipe.missing.length),
          style: ZadType.labelSmall.copyWith(color: color),
        ),
      ),
    );
  }
}

/// Opens one recipe as a full page (no sheet, no dialog on top of it).
Future<void> showRecipeSheet(BuildContext context, Recipe recipe) =>
    showRecipeDetail(context, recipe);

/// "٢٠ دقيقة · ~٤٥ ج.م", leaving out whatever the chef did not say.
String recipeMeta(
  BuildContext context,
  Recipe recipe,
  String currency,
) => <String>[
  if (recipe.prepMinutes > 0) context.l10n.chefMinutes(recipe.prepMinutes),
  if (recipe.costEstimate > 0)
    '~${recipe.costEstimate.round()}${currency.isEmpty ? '' : ' $currency'}',
].join(' · ');

/// A dish's drawing, from its name — Kotlin's `dishEmojiFor`, drawn instead
/// of an emoji, for when there is no photograph. Display only; nothing is
/// stored on it.
Widget dishArt(String name, double size) {
  // l10n: data-begin
  final kind = switch (name) {
    _ when name.contains('كشري') => ZadProductArt.koshari,
    _ when name.contains('بيض') => ZadProductArt.eggs,
    _ when name.contains('تونة') || name.contains('سمك') => ZadProductArt.fish,
    _ when name.contains('دجاج') || name.contains('فراخ') =>
      ZadProductArt.chicken,
    _ when name.contains('لحم') || name.contains('كفتة') => ZadProductArt.meat,
    _ when name.contains('أرز') || name.contains('رز') => ZadProductArt.rice,
    _ when name.contains('سلطة') => ZadProductArt.salad,
    _ when name.contains('مكرونة') || name.contains('باستا') =>
      ZadProductArt.pasta,
    _ when name.contains('خبز') || name.contains('عيش') => ZadProductArt.bread,
    _ => null,
  };
  // l10n: data-end
  return kind == null
      ? ZadArt.icon(ZadIconArt.pot, size: size)
      : ZadArt.product(kind, size: size);
}

/// «عجبتك؟»: like or dislike, sent through the outbox to `rate_recipe`, which
/// the next «شيف زاد» suggestions read. On the recipe sheet and on the full
/// recipe — the dialog is where the dish is actually cooked from, and with the
/// row only on the sheet 98 suggestions got no opinion at all (2026-09-29).
class RecipeRatingRow extends ConsumerWidget {
  /// Creates the row.
  const new({required this.recipe, super.key});

  /// The recipe rated.
  final Recipe recipe;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(recipesControllerProvider.notifier);
    final rating = ref.watch(
      recipesControllerProvider.select((v) => v.ratings[recipe.name]),
    );
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            context.l10n.chefRatePrompt,
            style: ZadType.bodySmall.copyWith(color: ZadColors.inkMuted),
          ),
        ),
        IconButton(
          onPressed: () => unawaited(controller.rate(recipe, liked: true)),
          isSelected: rating ?? false,
          color: ZadColors.inkMuted,
          selectedIcon: const Icon(ZadIcons.like, color: ZadColors.green700),
          icon: const Icon(ZadIcons.like),
          tooltip: context.l10n.chefLike,
        ),
        IconButton(
          onPressed: () => unawaited(controller.rate(recipe, liked: false)),
          isSelected: rating == false,
          color: ZadColors.inkMuted,
          selectedIcon: Icon(ZadIcons.dislike, color: ZadColors.terracottaRust),
          icon: const Icon(ZadIcons.dislike),
          tooltip: context.l10n.chefDislike,
        ),
      ],
    );
  }
}
