// lib/features/venues/presentation/widgets/venue_photo_sections.dart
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
import 'fullscreen_gallery.dart';

/// How many tiles show before a "view more" tile takes the last slot —
/// keeps the AI chat preview panel from turning into a long scroll of
/// photos. The full venue detail page doesn't use this (pass
/// `limited: false`) since it's a dedicated screen with room to spare.
const int _kPreviewLimit = 4;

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

  const FullMenuSection({
    super.key,
    required this.venueId,
    required this.dishesAsync,
    this.showSearch = false,
    this.initialSearchQuery,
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
                      'Menu',
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w500),
                    ),
                  ),
                  _CartButton(venueId: widget.venueId),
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
              group.categoryName ?? 'Other',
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

class _MenuRow extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final photoUrl = dish.photoUrl;

    return PressFeedback(
      scale: 0.98,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _open(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: photoUrl != null
                      ? Image.network(
                          photoUrl,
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
                        '${dish.price} GEL',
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
                            '~${dish.avgPrepMinutes} min',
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
                _AddToCartButton(venueId: venueId, dish: dish),
              ],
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

  const _AddToCartButton({required this.venueId, required this.dish});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;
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

  const _CartButton({required this.venueId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cart = ref.watch(cartProvider(venueId));
    final colorScheme = Theme.of(context).colorScheme;
    final count = cart.totalQuantity;

    return PressFeedback(
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () {
            HapticsService.tap();
            showCartReviewSheet(context, venueId: venueId);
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

/// Venue media photos tagged "menu" (menu board / printed menu shots) —
/// the AI chat preview panel's compact version of the same grid the full
/// venue detail page's Menu tab already shows (unlimited there; capped
/// here so the panel doesn't turn into a long scroll). Individual dishes
/// with real names/prices live in [FullMenuSection] instead
/// (venue_dishes), so there's no separate "food" media category to
/// duplicate that.
class MenuPhotosSection extends StatelessWidget {
  final AsyncValue<List<VenueMediaItem>> mediaAsync;

  const MenuPhotosSection({super.key, required this.mediaAsync});

  @override
  Widget build(BuildContext context) {
    return mediaAsync.when(
      data: (mediaList) {
        final menuItems = mediaList.where((m) => m.category == 'menu').toList();
        if (menuItems.isEmpty) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: Text(
              'No menu photos yet',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          );
        }
        final showViewMore = menuItems.length > _kPreviewLimit;
        final visible = showViewMore
            ? menuItems.take(_kPreviewLimit - 1).toList()
            : menuItems;
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: visible.length + (showViewMore ? 1 : 0),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
              childAspectRatio: 1,
            ),
            itemBuilder: (context, index) {
              if (showViewMore && index == visible.length) {
                return _ViewMoreGridTile(
                  count: menuItems.length - visible.length,
                  onTap: () => _showAllMenuPhotosSheet(context, menuItems),
                );
              }
              final item = visible[index];
              return _MenuPhotoTile(
                item: item,
                onTap: () => Navigator.of(context).push(
                  galleryRoute(
                    items: menuItems
                        .map((m) => GalleryPhoto(id: m.id, url: m.url))
                        .toList(),
                    initialIndex: menuItems.indexOf(item),
                  ),
                ),
              );
            },
          ),
        );
      },
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (_, _) => const SizedBox.shrink(),
    );
  }
}

void _showAllMenuPhotosSheet(BuildContext context, List<VenueMediaItem> items) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (context) => DraggableScrollableSheet(
      initialChildSize: 0.7,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollController) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Menu Photos', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            Expanded(
              child: GridView.builder(
                controller: scrollController,
                itemCount: items.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                  childAspectRatio: 1,
                ),
                itemBuilder: (context, index) {
                  final item = items[index];
                  return _MenuPhotoTile(
                    item: item,
                    onTap: () => Navigator.of(context).push(
                      galleryRoute(
                        items: items
                            .map((m) => GalleryPhoto(id: m.id, url: m.url))
                            .toList(),
                        initialIndex: index,
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _MenuPhotoTile extends StatelessWidget {
  final VenueMediaItem item;
  final VoidCallback onTap;

  const _MenuPhotoTile({required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return PressFeedback(
      scale: 0.97,
      child: GestureDetector(
        onTap: onTap,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Hero(
                tag: mediaHeroTag(item.id),
                child: Image.network(
                  item.url,
                  fit: BoxFit.cover,
                  loadingBuilder: (context, child, progress) {
                    if (progress == null) return child;
                    return AppShimmer(
                      child: Container(
                        color: Theme.of(
                          context,
                        ).colorScheme.surfaceContainerHigh,
                      ),
                    );
                  },
                  errorBuilder: (_, _, _) => Container(
                    color: Colors.grey.shade300,
                    child: const Icon(Icons.broken_image_outlined),
                  ),
                ),
              ),
              if (item.label != null && item.label!.isNotEmpty)
                Positioned(
                  left: 8,
                  bottom: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      item.label!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ViewMoreGridTile extends StatelessWidget {
  final int count;
  final VoidCallback onTap;

  const _ViewMoreGridTile({required this.count, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
        ),
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.grid_view_rounded, color: colorScheme.primary),
            const SizedBox(height: 4),
            Text(
              '+$count',
              style: TextStyle(
                color: colorScheme.primary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
