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
class FullMenuSection extends StatelessWidget {
  final AsyncValue<List<VenueDish>> dishesAsync;

  const FullMenuSection({super.key, required this.dishesAsync});

  @override
  Widget build(BuildContext context) {
    return dishesAsync.maybeWhen(
      data: (dishes) {
        if (dishes.isEmpty) return const SizedBox.shrink();
        final sorted = [...dishes]
          ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 4),
              child: Text(
                'Menu',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w500),
              ),
            ),
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 20),
              itemCount: sorted.length,
              separatorBuilder: (context, _) => Divider(
                height: 1,
                color: Theme.of(
                  context,
                ).colorScheme.outlineVariant.withValues(alpha: 0.5),
              ),
              itemBuilder: (context, index) => _MenuRow(dish: sorted[index]),
            ),
          ],
        );
      },
      orElse: () => const SizedBox.shrink(),
    );
  }
}

class _MenuRow extends StatelessWidget {
  final VenueDish dish;

  const _MenuRow({required this.dish});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final photoUrl = dish.photoUrl;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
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
                    errorBuilder: (_, __, ___) =>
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
        ],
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
