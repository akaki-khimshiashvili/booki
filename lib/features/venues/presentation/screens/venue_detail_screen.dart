// lib/features/venues/presentation/screens/venue_detail_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../providers/venue_detail_provider.dart';
import '../../data/venue_detail_model.dart';
import '../widgets/review_section.dart';
import '../../../../core/utils/text_formatting.dart';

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
          return DefaultTabController(
            length: 3,
            child: SafeArea(
              bottom: false,
              child: Column(
                children: [
                  // Cover photo with a floating back button on top
                  SizedBox(
                    height: 220,
                    width: double.infinity,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        mediaAsync.when(
                          data: (mediaList) {
                            final cover = mediaList.isNotEmpty
                                ? mediaList.first.url
                                : null;
                            return cover != null
                                ? Image.network(
                                    cover,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => Container(
                                      color: Colors.grey.shade300,
                                      child: const Icon(
                                        Icons.image_not_supported_outlined,
                                      ),
                                    ),
                                  )
                                : Container(color: Colors.grey.shade300);
                          },
                          loading: () => Container(color: Colors.grey.shade200),
                          error: (_, __) =>
                              Container(color: Colors.grey.shade300),
                        ),
                        Positioned(
                          top: 8,
                          left: 8,
                          child: SafeArea(
                            bottom: false,
                            child: CircleAvatar(
                              backgroundColor: Colors.black.withValues(
                                alpha: 0.5,
                              ),
                              child: IconButton(
                                icon: const Icon(
                                  Icons.arrow_back,
                                  color: Colors.white,
                                ),
                                onPressed: () => Navigator.of(context).pop(),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          venue.title,
                          style: Theme.of(context).textTheme.headlineSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 6),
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
                                .map(
                                  (c) => Chip(
                                    label: Text(formatEnumLabel(c)),
                                    visualDensity: VisualDensity.compact,
                                  ),
                                )
                                .toList(),
                          ),
                        ],
                      ],
                    ),
                  ),

                  const TabBar(
                    tabs: [
                      Tab(text: 'Overview'),
                      Tab(text: 'Menu'),
                      Tab(text: 'About'),
                    ],
                  ),

                  Expanded(
                    child: TabBarView(
                      children: [
                        _OverviewTab(venue: venue, mediaAsync: mediaAsync),
                        _MenuTab(mediaAsync: mediaAsync),
                        _AboutTab(venue: venue),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Failed to load venue: $err')),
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
}

// ---------------------------------------------------------------------
// Overview tab: location, contact info, Highlights (exterior/interior)
// ---------------------------------------------------------------------
class _OverviewTab extends StatelessWidget {
  final VenueDetail venue;
  final AsyncValue<List<VenueMediaItem>> mediaAsync;

  const _OverviewTab({required this.venue, required this.mediaAsync});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        if (venue.addressLine != null) ...[
          Row(
            children: [
              const Icon(Icons.location_on_outlined, size: 18),
              const SizedBox(width: 6),
              Expanded(child: Text(venue.addressLine!)),
            ],
          ),
          const SizedBox(height: 20),
        ],

        _buildContactRow(context, venue),

        mediaAsync.when(
          data: (mediaList) {
            final highlights = mediaList
                .where(
                  (m) => m.category == 'exterior' || m.category == 'interior',
                )
                .toList();
            if (highlights.isEmpty) return const SizedBox.shrink();

            return Padding(
              padding: const EdgeInsets.only(top: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Highlights',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: highlights.length,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 8,
                          mainAxisSpacing: 8,
                          childAspectRatio: 1,
                        ),
                    itemBuilder: (context, index) {
                      return GestureDetector(
                        onTap: () => _openGallery(context, highlights, index),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.network(
                            highlights[index].url,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Container(
                              color: Colors.grey.shade300,
                              child: const Icon(Icons.broken_image_outlined),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            );
          },
          loading: () => const Padding(
            padding: EdgeInsets.only(top: 24),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (_, __) => const SizedBox.shrink(),
        ),
      ],
    );
  }

  Widget _buildContactRow(BuildContext context, VenueDetail venue) {
    final actions = <Widget>[];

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

    if (actions.isEmpty) return const SizedBox.shrink();

    return Wrap(spacing: 12, runSpacing: 8, children: actions);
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
}

// ---------------------------------------------------------------------
// Menu tab: menu photos + food photos
// ---------------------------------------------------------------------
class _MenuTab extends StatelessWidget {
  final AsyncValue<List<VenueMediaItem>> mediaAsync;

  const _MenuTab({required this.mediaAsync});

  @override
  Widget build(BuildContext context) {
    return mediaAsync.when(
      data: (mediaList) {
        final menuItems = mediaList.where((m) => m.category == 'menu').toList();
        final foodItems = mediaList.where((m) => m.category == 'food').toList();

        if (menuItems.isEmpty && foodItems.isEmpty) {
          return const Center(child: Text('No menu or food photos yet'));
        }

        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (menuItems.isNotEmpty) ...[
              Text(
                'Menu',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              _PhotoGrid(items: menuItems),
              const SizedBox(height: 24),
            ],
            if (foodItems.isNotEmpty) ...[
              Text(
                'Food',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              _PhotoGrid(items: foodItems),
            ],
          ],
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, __) => const Center(child: Text('Failed to load photos')),
    );
  }
}

class _PhotoGrid extends StatelessWidget {
  final List<VenueMediaItem> items;

  const _PhotoGrid({required this.items});

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: items.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
        childAspectRatio: 1,
      ),
      itemBuilder: (context, index) {
        return GestureDetector(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) =>
                  _FullscreenGallery(items: items, initialIndex: index),
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.network(
              items[index].url,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(
                color: Colors.grey.shade300,
                child: const Icon(Icons.broken_image_outlined),
              ),
            ),
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------
// About tab: description (placeholder for now — expand later)
// ---------------------------------------------------------------------
class _AboutTab extends StatelessWidget {
  final VenueDetail venue;

  const _AboutTab({required this.venue});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        if (venue.description != null && venue.description!.isNotEmpty)
          Text(
            venue.description!,
            style: Theme.of(context).textTheme.bodyMedium,
          )
        else
          Text(
            'No additional information yet.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        const SizedBox(height: 24),
        ReviewSection(venueId: venue.id),
      ],
    );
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
