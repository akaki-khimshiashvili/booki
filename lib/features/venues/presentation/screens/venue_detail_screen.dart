// lib/features/venues/presentation/screens/venue_detail_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../providers/venue_detail_provider.dart';
import '../../data/venue_detail_model.dart';

class VenueDetailScreen extends ConsumerWidget {
  final String venueId;

  const VenueDetailScreen({super.key, required this.venueId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detailAsync = ref.watch(venueDetailProvider(venueId));
    final mediaAsync = ref.watch(venueMediaProvider(venueId));

    return Scaffold(
      body: detailAsync.when(
        data: (venue) {
          return CustomScrollView(
            slivers: [
              SliverAppBar(
                expandedHeight: 240,
                pinned: true,
                flexibleSpace: FlexibleSpaceBar(
                  background: mediaAsync.when(
                    data: (mediaList) {
                      final cover = mediaList.isNotEmpty
                          ? mediaList.first.url
                          : null;
                      return cover != null
                          ? Image.network(cover, fit: BoxFit.cover)
                          : Container(color: Colors.grey.shade300);
                    },
                    loading: () => Container(color: Colors.grey.shade200),
                    error: (_, __) => Container(color: Colors.grey.shade300),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        venue.title,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          ..._buildStars(venue.ratingAvg),
                          const SizedBox(width: 8),
                          Text(
                            '${venue.ratingAvg.toStringAsFixed(1)} (${venue.ratingCount} reviews)',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ],
                      ),
                      if (venue.cuisines.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          children: venue.cuisines
                              .map((c) => Chip(label: Text(c)))
                              .toList(),
                        ),
                      ],
                      if (venue.addressLine != null) ...[
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            const Icon(Icons.location_on_outlined, size: 18),
                            const SizedBox(width: 6),
                            Expanded(child: Text(venue.addressLine!)),
                          ],
                        ),
                      ],
                      if (venue.description != null &&
                          venue.description!.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        Text(
                          venue.description!,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                      const SizedBox(height: 20),
                      _buildContactRow(context, venue),

                      // Category-grouped gallery
                      mediaAsync.when(
                        data: (mediaList) => _buildGallery(context, mediaList),
                        loading: () => const Padding(
                          padding: EdgeInsets.only(top: 20),
                          child: Center(child: CircularProgressIndicator()),
                        ),
                        error: (_, __) => const SizedBox.shrink(),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Failed to load venue: $err')),
      ),
    );
  }

  Widget _buildGallery(BuildContext context, List<VenueMediaItem> mediaList) {
    if (mediaList.isEmpty) return const SizedBox.shrink();

    const categoryOrder = ['exterior', 'interior', 'menu', 'food'];
    final grouped = <String, List<VenueMediaItem>>{};
    for (final item in mediaList) {
      grouped.putIfAbsent(item.category, () => []).add(item);
    }

    final orderedCategories = [
      ...categoryOrder.where((c) => grouped.containsKey(c)),
      ...grouped.keys.where((c) => !categoryOrder.contains(c)),
    ];

    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: orderedCategories.map((category) {
          final items = grouped[category]!;
          return Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _categoryLabel(category),
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 100,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      return GestureDetector(
                        onTap: () => _openGallery(context, items, index),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.network(
                            items[index].url,
                            width: 100,
                            height: 100,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Container(
                              width: 100,
                              height: 100,
                              color: Colors.grey.shade300,
                              child: const Icon(Icons.broken_image_outlined),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  String _categoryLabel(String category) {
    switch (category) {
      case 'exterior':
        return 'Exterior';
      case 'interior':
        return 'Interior';
      case 'menu':
        return 'Menu';
      case 'food':
        return 'Food';
      default:
        return category.isNotEmpty
            ? category[0].toUpperCase() + category.substring(1)
            : category;
    }
  }

  void _openGallery(
    BuildContext context,
    List<VenueMediaItem> items,
    int initialIndex,
  ) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            _FullscreenGallery(items: items, initialIndex: initialIndex),
      ),
    );
  }

  List<Widget> _buildStars(double rating) {
    final rounded = rating.round().clamp(0, 5);
    return List.generate(5, (i) {
      return Icon(
        i < rounded ? Icons.star : Icons.star_border,
        size: 18,
        color: Colors.amber,
      );
    });
  }

  Widget _buildContactRow(BuildContext context, VenueDetail venue) {
    final actions = <Widget>[];

    if (venue.phone != null) {
      actions.add(
        _ContactButton(
          icon: Icons.phone,
          label: 'Call',
          onTap: () => launchUrl(Uri.parse('tel:${venue.phone}')),
        ),
      );
    }
    if (venue.whatsapp != null) {
      actions.add(
        _ContactButton(
          icon: Icons.chat_bubble_outline,
          label: 'WhatsApp',
          onTap: () => launchUrl(Uri.parse('https://wa.me/${venue.whatsapp}')),
        ),
      );
    }
    if (venue.instagramUrl != null) {
      actions.add(
        _ContactButton(
          icon: Icons.camera_alt_outlined,
          label: 'Instagram',
          onTap: () => launchUrl(Uri.parse(venue.instagramUrl!)),
        ),
      );
    }
    if (venue.facebookUrl != null) {
      actions.add(
        _ContactButton(
          icon: Icons.facebook_outlined,
          label: 'Facebook',
          onTap: () => launchUrl(Uri.parse(venue.facebookUrl!)),
        ),
      );
    }
    if (venue.telegramUrl != null) {
      actions.add(
        _ContactButton(
          icon: Icons.send_outlined,
          label: 'Telegram',
          onTap: () => launchUrl(Uri.parse(venue.telegramUrl!)),
        ),
      );
    }
    if (venue.websiteUrl != null) {
      actions.add(
        _ContactButton(
          icon: Icons.language,
          label: 'Website',
          onTap: () => launchUrl(Uri.parse(venue.websiteUrl!)),
        ),
      );
    }
    if (venue.woltUrl != null) {
      actions.add(
        _ContactButton(
          icon: Icons.delivery_dining_outlined,
          label: 'Wolt',
          onTap: () => launchUrl(Uri.parse(venue.woltUrl!)),
        ),
      );
    }
    if (venue.boltFoodUrl != null) {
      actions.add(
        _ContactButton(
          icon: Icons.delivery_dining_outlined,
          label: 'Bolt Food',
          onTap: () => launchUrl(Uri.parse(venue.boltFoodUrl!)),
        ),
      );
    }

    if (actions.isEmpty) return const SizedBox.shrink();

    return Wrap(spacing: 12, runSpacing: 8, children: actions);
  }
}

class _ContactButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _ContactButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 18),
      label: Text(label),
    );
  }
}

class _FullscreenGallery extends StatelessWidget {
  final List<VenueMediaItem> items;
  final int initialIndex;

  const _FullscreenGallery({required this.items, required this.initialIndex});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: PageView.builder(
        controller: PageController(initialPage: initialIndex),
        itemCount: items.length,
        itemBuilder: (context, index) {
          return Center(
            child: InteractiveViewer(
              child: Image.network(
                items[index].url,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const Icon(
                  Icons.broken_image_outlined,
                  color: Colors.white54,
                  size: 48,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
