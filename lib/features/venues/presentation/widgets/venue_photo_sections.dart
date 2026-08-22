// lib/features/venues/presentation/widgets/venue_photo_sections.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/venue_detail_model.dart';
import 'fullscreen_gallery.dart';

/// How many tiles show before a "view more" tile takes the last slot —
/// keeps the AI chat preview panel from turning into a long scroll of
/// photos. The full venue detail page doesn't use this (pass
/// `limited: false`) since it's a dedicated screen with room to spare.
const int _kPreviewLimit = 4;

/// Dish photos (venue_dishes.photo_path) — the same dishes the AI chat's
/// own document/context already knows by name and price (see
/// compileVenueDocument's "Signature dishes" and ai-chat's Menu line),
/// shown here so a dish isn't just described, it's pictured. Renders
/// nothing at all (no dangling "Dishes" label) for venues where no dish
/// has a photo yet.
///
/// [limited] (the AI chat preview panel) shows up to [_kPreviewLimit]
/// dishes in a horizontal strip, with a "view more" tile opening a sheet
/// for the rest. Not limited (the full venue detail page's Menu tab)
/// shows every photographed dish in a grid.
class DishesSection extends StatelessWidget {
  final AsyncValue<List<VenueDish>> dishesAsync;
  final bool limited;

  const DishesSection({
    super.key,
    required this.dishesAsync,
    this.limited = true,
  });

  @override
  Widget build(BuildContext context) {
    return dishesAsync.maybeWhen(
      data: (dishes) {
        final photographed = dishes.where((d) => d.photoUrl != null).toList();
        if (photographed.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 4),
              child: Text(
                'Dishes',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w500),
              ),
            ),
            limited
                ? _DishesStrip(dishes: photographed)
                : _DishesGrid(dishes: photographed),
          ],
        );
      },
      orElse: () => const SizedBox.shrink(),
    );
  }
}

class _DishesStrip extends StatelessWidget {
  final List<VenueDish> dishes;

  const _DishesStrip({required this.dishes});

  @override
  Widget build(BuildContext context) {
    final showViewMore = dishes.length > _kPreviewLimit;
    final visible = showViewMore
        ? dishes.take(_kPreviewLimit - 1).toList()
        : dishes;
    return SizedBox(
      height: 150,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        scrollDirection: Axis.horizontal,
        itemCount: visible.length + (showViewMore ? 1 : 0),
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          if (showViewMore && index == visible.length) {
            return SizedBox(
              width: 120,
              child: _ViewMoreTile(
                count: dishes.length - visible.length,
                onTap: () => _showAllDishesSheet(context, dishes),
              ),
            );
          }
          final dish = visible[index];
          return SizedBox(
            width: 120,
            child: _DishTile(
              dish: dish,
              onTap: () => Navigator.of(context).push(
                galleryRoute(
                  items: dishes
                      .map((d) => GalleryPhoto(id: d.id, url: d.photoUrl!))
                      .toList(),
                  initialIndex: dishes.indexOf(dish),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _DishesGrid extends StatelessWidget {
  final List<VenueDish> dishes;

  const _DishesGrid({required this.dishes});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: dishes.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 12,
          mainAxisSpacing: 16,
          childAspectRatio: 0.85,
        ),
        itemBuilder: (context, index) {
          final dish = dishes[index];
          return _DishTile(
            dish: dish,
            onTap: () => Navigator.of(context).push(
              galleryRoute(
                items: dishes
                    .map((d) => GalleryPhoto(id: d.id, url: d.photoUrl!))
                    .toList(),
                initialIndex: index,
              ),
            ),
          );
        },
      ),
    );
  }
}

void _showAllDishesSheet(BuildContext context, List<VenueDish> dishes) {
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
            Text('All Dishes', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            Expanded(
              child: GridView.builder(
                controller: scrollController,
                itemCount: dishes.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 16,
                  childAspectRatio: 0.85,
                ),
                itemBuilder: (context, index) {
                  final dish = dishes[index];
                  return _DishTile(
                    dish: dish,
                    onTap: () => Navigator.of(context).push(
                      galleryRoute(
                        items: dishes
                            .map(
                              (d) => GalleryPhoto(id: d.id, url: d.photoUrl!),
                            )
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

class _DishTile extends StatelessWidget {
  final VenueDish dish;
  final VoidCallback onTap;

  const _DishTile({required this.dish, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 1.2,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Hero(
                tag: mediaHeroTag(dish.id),
                child: Image.network(
                  dish.photoUrl!,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    color: Colors.grey.shade300,
                    child: const Icon(Icons.restaurant_outlined),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            dish.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
          ),
          if (dish.price != null)
            Text(
              '${dish.price} GEL',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );
  }
}

class _ViewMoreTile extends StatelessWidget {
  final int count;
  final VoidCallback onTap;

  const _ViewMoreTile({required this.count, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 1.2,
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
          ),
          const SizedBox(height: 4),
          Text(
            'View all',
            maxLines: 1,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

/// Venue media photos tagged "menu" (menu board / printed menu shots) —
/// the AI chat preview panel's compact version of the same grid the full
/// venue detail page's Menu tab already shows (unlimited there; capped
/// here so the panel doesn't turn into a long scroll). Individual food
/// items live in [DishesSection] instead (venue_dishes), so there's no
/// separate "food" media category to duplicate that.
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
      error: (_, __) => const SizedBox.shrink(),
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
    return GestureDetector(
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
                errorBuilder: (_, __, ___) => Container(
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
