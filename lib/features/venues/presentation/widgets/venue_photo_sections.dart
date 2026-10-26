// lib/features/venues/presentation/widgets/venue_photo_sections.dart
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/services/haptics_service.dart';
import '../../../../core/widgets/liquid_glass.dart';
import '../../../../core/widgets/press_feedback.dart';
import '../../../../core/widgets/shimmer_box.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../booking/data/cart_item.dart';
import '../../../booking/presentation/providers/cart_provider.dart';
import '../../../booking/presentation/widgets/cart_review_sheet.dart';
import '../../data/venue_detail_model.dart';
import 'dish_detail_card.dart';

/// The venue's real menu, one row per dish — every item from
/// venue_dishes, not just the ones with a photo. Shown both on the full
/// venue detail page's Menu tab and in the AI chat's venue preview panel
/// (see [VenuePreviewPage]) — the same real dish data the AI chat already
/// grounds its recommendations and budget math in, made visible here too,
/// instead of the diner having to take the AI's word for what's on the
/// menu. Each row: a photo on the left when the dish has one (a plain
/// placeholder otherwise, so rows
/// stay aligned whether or not every dish has been photographed), the
/// name and a short description in the middle, and price plus average
/// prep time at the end.
///
/// [showSearch] adds a [GlassSearchField] above the list, filtering rows
/// by name/description as it's typed — a real menu can run to dozens of
/// items, and scanning all of them for one dish doesn't scale the way a
/// short list does. Off by default so the AI chat preview panel's compact
/// menu (see [VenuePreviewPage]) is unaffected; the venue detail page's
/// Menu tab turns it on. [initialSearchQuery] seeds that field already
/// typed in — used when a diner arrives here straight from a food-name
/// match on the venue list, so the menu is already filtered to the same
/// dish they searched for instead of landing blank.
class FullMenuSection extends StatefulWidget {
  final String venueId;
  final AsyncValue<List<VenueDish>> dishesAsync;
  final bool showSearch;
  final String? initialSearchQuery;

  /// Called after the diner taps "Done" on the order opened from the bag
  /// button. The booking flow's menu closes itself here; the venue page's
  /// own Menu tab leaves it null and simply stays put.
  final VoidCallback? onOrderDone;

  const FullMenuSection({
    super.key,
    required this.venueId,
    required this.dishesAsync,
    this.showSearch = false,
    this.initialSearchQuery,
    this.onOrderDone,
  });

  @override
  State<FullMenuSection> createState() => _FullMenuSectionState();
}

class _FullMenuSectionState extends State<FullMenuSection> {
  late String _query = widget.initialSearchQuery ?? '';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return widget.dishesAsync.maybeWhen(
      data: (dishes) {
        if (dishes.isEmpty) return const SizedBox.shrink();

        final query = _query.trim().toLowerCase();
        final visibleDishes = query.isEmpty
            ? dishes
            : dishes.where((dish) {
                if (dish.name.toLowerCase().contains(query)) return true;
                final description = dish.description;
                return description != null &&
                    description.toLowerCase().contains(query);
              }).toList();

        final groups = _groupDishesByCategory(visibleDishes);
        // Most venues haven't set up categories yet — in that case
        // there's exactly one group and it's the uncategorized bucket, so
        // fall back to the original flat list (no "Other" header) rather
        // than showing every menu a category label it never opted into.
        final isFlat = groups.length == 1 && groups.single.categoryName == null;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      AppLocalizations.of(context)!.tabMenu,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  _CartButton(
                    venueId: widget.venueId,
                    onOrderDone: widget.onOrderDone,
                  ),
                ],
              ),
            ),
            if (widget.showSearch)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                child: GlassSearchField(
                  hintText: l10n.menuSearchHint,
                  initialValue: _query,
                  onChanged: (value) => setState(() => _query = value),
                ),
              ),
            if (visibleDishes.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                child: Text(
                  l10n.menuSearchEmpty,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              )
            else
              for (final group in groups)
                _MenuCategoryGroup(
                  venueId: widget.venueId,
                  group: group,
                  showHeader: !isFlat,
                ),
          ],
        );
      },
      orElse: () => const SizedBox.shrink(),
    );
  }
}

/// One menu category's dishes, in display order. [categoryName] is null
/// for the "no category picked" bucket.
class _DishGroup {
  final String? categoryName;
  final List<VenueDish> dishes;

  const _DishGroup({required this.categoryName, required this.dishes});
}

/// Buckets dishes by their venue-defined category (in the owner's chosen
/// order), with dishes left uncategorized trailing in their own group —
/// category first, then its foods, matching how owners set the menu up.
List<_DishGroup> _groupDishesByCategory(List<VenueDish> dishes) {
  final byCategoryId = <String, List<VenueDish>>{};
  final categoryOrder = <String, int>{};
  final categoryNames = <String, String>{};
  final uncategorized = <VenueDish>[];

  for (final dish in dishes) {
    final categoryId = dish.categoryId;
    final categoryName = dish.categoryName;
    if (categoryId == null || categoryName == null) {
      uncategorized.add(dish);
      continue;
    }
    byCategoryId.putIfAbsent(categoryId, () => []).add(dish);
    categoryOrder[categoryId] = dish.categorySortOrder;
    categoryNames[categoryId] = categoryName;
  }

  final orderedCategoryIds = byCategoryId.keys.toList()
    ..sort((a, b) => categoryOrder[a]!.compareTo(categoryOrder[b]!));

  final groups = [
    for (final categoryId in orderedCategoryIds)
      _DishGroup(
        categoryName: categoryNames[categoryId],
        dishes: byCategoryId[categoryId]!
          ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder)),
      ),
  ];

  if (uncategorized.isNotEmpty) {
    groups.add(
      _DishGroup(
        categoryName: null,
        dishes: uncategorized
          ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder)),
      ),
    );
  }

  return groups;
}

class _MenuCategoryGroup extends StatelessWidget {
  final String venueId;
  final _DishGroup group;
  final bool showHeader;

  const _MenuCategoryGroup({
    required this.venueId,
    required this.group,
    required this.showHeader,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showHeader)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
            child: Text(
              group.categoryName ??
                  AppLocalizations.of(context)!.dishCategoryOther,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.primary,
              ),
            ),
          ),
        ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          itemCount: group.dishes.length,
          separatorBuilder: (context, _) => Divider(
            height: 1,
            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
          ),
          itemBuilder: (context, index) =>
              _MenuRow(venueId: venueId, dish: group.dishes[index]),
        ),
      ],
    );
  }
}

/// A dish the venue has marked unavailable today (booki-partner's Menu
/// tab) stays listed, greyed out with an "Unavailable today" note, but
/// can't be opened or added -- see [soldOutDishIdsProvider].
class _MenuRow extends ConsumerWidget {
  final String venueId;
  final VenueDish dish;

  const _MenuRow({required this.venueId, required this.dish});

  void _open(BuildContext context) {
    // Anchors the popup to this row's own on-screen center (not the exact
    // finger pixel — a stable target beats a jittery one) so it grows out
    // of the row that was tapped (apple-design §7).
    final box = context.findRenderObject() as RenderBox;
    final origin = box.localToGlobal(box.size.center(Offset.zero));
    HapticsService.tap();
    showDishDetailCard(context, venueId: venueId, dish: dish, origin: origin);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final photoUrl = dish.photoUrl;
    final soldOut =
        ref
            .watch(soldOutDishIdsProvider(venueId))
            .valueOrNull
            ?.contains(dish.id) ??
        false;

    return PressFeedback(
      scale: 0.98,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: soldOut ? null : () => _open(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
            child: Opacity(
              opacity: soldOut ? 0.5 : 1,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: photoUrl != null
                        ? Image(
                            image: CachedNetworkImageProvider(photoUrl),
                            width: 56,
                            height: 56,
                            fit: BoxFit.cover,
                            loadingBuilder: (context, child, progress) {
                              if (progress == null) return child;
                              return AppShimmer(
                                child: Container(
                                  width: 56,
                                  height: 56,
                                  color: colorScheme.surfaceContainerHigh,
                                ),
                              );
                            },
                            errorBuilder: (_, _, _) =>
                                _MenuRow._placeholderThumb(colorScheme),
                          )
                        : _MenuRow._placeholderThumb(colorScheme),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          dish.name,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (soldOut) ...[
                          const SizedBox(height: 2),
                          Text(
                            AppLocalizations.of(context)!.dishUnavailableToday,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.error,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                        if (dish.description != null &&
                            dish.description!.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            dish.description!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (dish.price != null)
                        Text(
                          AppLocalizations.of(
                            context,
                          )!.priceGel('${dish.price}'),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      if (dish.avgPrepMinutes != null) ...[
                        const SizedBox(height: 3),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.schedule_outlined,
                              size: 13,
                              color: colorScheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              AppLocalizations.of(
                                context,
                              )!.prepMinutes(dish.avgPrepMinutes!),
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(width: 8),
                  _AddToCartButton(
                    venueId: venueId,
                    dish: dish,
                    soldOut: soldOut,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  static Widget _placeholderThumb(ColorScheme colorScheme) {
    return Container(
      width: 56,
      height: 56,
      color: colorScheme.surfaceContainerHigh,
      child: Icon(
        Icons.restaurant_outlined,
        size: 22,
        color: colorScheme.onSurfaceVariant,
      ),
    );
  }
}

/// The "add this dish to my order" button on every menu row — tapping it
/// adds one of [dish] to [venueId]'s cart (see cart_provider.dart),
/// topping up the quantity rather than duplicating the line if it's
/// already in there, so ordering "2 carbonaras" is just two taps here.
/// Sits inside the row's own InkWell (see _MenuRow) but, being its own
/// tappable widget, captures the tap itself instead of also opening the
/// dish detail card underneath it.
class _AddToCartButton extends ConsumerWidget {
  final String venueId;
  final VenueDish dish;
  final bool soldOut;

  const _AddToCartButton({
    required this.venueId,
    required this.dish,
    required this.soldOut,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;
    if (soldOut) {
      return Padding(
        padding: const EdgeInsets.all(6),
        child: Icon(Icons.block, size: 18, color: colorScheme.onSurfaceVariant),
      );
    }
    return PressFeedback(
      child: Material(
        color: colorScheme.primary,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () {
            HapticsService.tap();
            ref.read(cartProvider(venueId).notifier).add(dish);
          },
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Icon(Icons.add, size: 18, color: colorScheme.onPrimary),
          ),
        ),
      ),
    );
  }
}

/// Opens the current venue's cart (see cart_review_sheet.dart) from the
/// menu header — an icon alone when empty, a small badge with the running
/// item count once something's been added, so "you have an order started"
/// stays visible while scrolling the rest of the menu.
class _CartButton extends ConsumerWidget {
  final String venueId;
  final VoidCallback? onOrderDone;

  const _CartButton({required this.venueId, this.onOrderDone});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Sits on every menu, so a dish that sells out while the diner is
    // browsing leaves their cart right away.
    watchSoldOutDishes(ref, context, venueId);
    final cart = ref.watch(cartProvider(venueId));
    final colorScheme = Theme.of(context).colorScheme;
    final count = cart.totalQuantity;

    return PressFeedback(
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () async {
            HapticsService.tap();
            final done = await showCartReviewSheet(context, venueId: venueId);
            if (done == true) onOrderDone?.call();
          },
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(
                  Icons.shopping_bag_outlined,
                  color: count > 0
                      ? colorScheme.primary
                      : colorScheme.onSurfaceVariant,
                ),
                if (count > 0)
                  Positioned(
                    right: -4,
                    top: -4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: colorScheme.primary,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      constraints: const BoxConstraints(minWidth: 16),
                      child: Text(
                        '$count',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: colorScheme.onPrimary,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
