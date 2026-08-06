// lib/features/venues/presentation/screens/venue_detail_screen.dart
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../providers/venue_detail_provider.dart';
import '../../data/venue_detail_model.dart';
import '../widgets/review_section.dart';
import '../../../../core/utils/text_formatting.dart';
import '../widgets/venue_location_section.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import '../widgets/social_contact_button.dart';
import '../../../../core/widgets/open_status_badge.dart';
import '../../../../core/services/haptics_service.dart';
import '../../../booking/presentation/screens/booking_screen.dart';
import '../../../../l10n/generated/app_localizations.dart';

const double _kHeaderHeight = 335;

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
            child: ScrollConfiguration(
              behavior: const _NoGlowScrollBehavior(),
              child: NestedScrollView(
                headerSliverBuilder: (context, innerBoxIsScrolled) {
                  return [
                    SliverOverlapAbsorber(
                      handle: NestedScrollView.sliverOverlapAbsorberHandleFor(
                        context,
                      ),
                      sliver: SliverAppBar(
                        floating: true,
                        snap: true,
                        pinned: false,
                        automaticallyImplyLeading: false,
                        toolbarHeight: 0,
                        collapsedHeight: 0,
                        expandedHeight: _kHeaderHeight,
                        backgroundColor: Theme.of(
                          context,
                        ).scaffoldBackgroundColor,
                        surfaceTintColor: Colors.transparent,
                        elevation: 0,
                        scrolledUnderElevation: 0,
                        flexibleSpace: FlexibleSpaceBar(
                          background: _VenueHeader(
                            venue: venue,
                            mediaAsync: mediaAsync,
                          ),
                        ),
                      ),
                    ),
                    SliverPersistentHeader(
                      pinned: true,
                      delegate: _TabBarDelegate(
                        TabBar(
                          labelColor: Theme.of(context).colorScheme.primary,
                          unselectedLabelColor: Theme.of(
                            context,
                          ).colorScheme.onSurfaceVariant,
                          tabs: const [
                            Tab(text: 'Overview'),
                            Tab(text: 'Menu'),
                            Tab(text: 'About'),
                          ],
                        ),
                      ),
                    ),
                  ];
                },
                body: TabBarView(
                  children: [
                    _OverviewTab(venue: venue, mediaAsync: mediaAsync),
                    _MenuTab(mediaAsync: mediaAsync),
                    _AboutTab(venue: venue),
                  ],
                ),
              ),
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Failed to load venue: $err')),
      ),
    );
  }
}

// ---------------------------------------------------------------------
// Header: cover photo + back button + title/rating/cuisine chips.
// Fixed height (_kHeaderHeight) so it matches expandedHeight exactly —
// no runtime measurement, no async-font timing issues.
// ---------------------------------------------------------------------
class _VenueHeader extends StatelessWidget {
  final VenueDetail venue;
  final AsyncValue<List<VenueMediaItem>> mediaAsync;

  const _VenueHeader({required this.venue, required this.mediaAsync});

  @override
  Widget build(BuildContext context) {
    // Cap how many cuisine chips render, so the header's height stays
    // predictable even for venues tagged with many cuisines
    const maxCuisinesShown = 3;
    final displayedCuisines = venue.cuisines.take(maxCuisinesShown).toList();
    final remainingCount = venue.cuisines.length - displayedCuisines.length;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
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
                error: (_, __) => Container(color: Colors.grey.shade300),
              ),
              Positioned(
                top: 8,
                left: 8,
                child: SafeArea(
                  bottom: false,
                  child: CircleAvatar(
                    backgroundColor: Colors.black.withValues(alpha: 0.5),
                    child: IconButton(
                      icon: const Icon(Icons.arrow_back, color: Colors.white),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                venue.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              OpenStatusBadge(
                isOpen: venue.isOpen,
                nextOpenDay: venue.nextOpenDay,
                nextOpenTime: venue.nextOpenTime,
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
              if (displayedCuisines.isNotEmpty) ...[
                const SizedBox(height: 6),
                SizedBox(
                  height: 32, // one line of chips, always — never wraps
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      ...displayedCuisines.map(
                        (c) => Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: Chip(
                            label: Text(formatEnumLabel(c)),
                            visualDensity: VisualDensity.compact,
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                          ),
                        ),
                      ),
                      if (remainingCount > 0)
                        Chip(
                          label: Text('+$remainingCount more'),
                          visualDensity: VisualDensity.compact,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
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

class _TabBarDelegate extends SliverPersistentHeaderDelegate {
  final TabBar tabBar;

  _TabBarDelegate(this.tabBar);

  @override
  double get minExtent => tabBar.preferredSize.height;

  @override
  double get maxExtent => tabBar.preferredSize.height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: tabBar,
    );
  }

  @override
  bool shouldRebuild(covariant _TabBarDelegate oldDelegate) {
    return oldDelegate.tabBar != tabBar;
  }
}

// Disables the default Android overscroll glow/stretch effect entirely
class _NoGlowScrollBehavior extends ScrollBehavior {
  const _NoGlowScrollBehavior();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    return child;
  }
}

// ---------------------------------------------------------------------
// Overview tab
// ---------------------------------------------------------------------
class _OverviewTab extends StatelessWidget {
  final VenueDetail venue;
  final AsyncValue<List<VenueMediaItem>> mediaAsync;

  const _OverviewTab({required this.venue, required this.mediaAsync});

  @override
  Widget build(BuildContext context) {
    return Builder(
      builder: (context) {
        return CustomScrollView(
          slivers: [
            SliverOverlapInjector(
              handle: NestedScrollView.sliverOverlapAbsorberHandleFor(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.all(20),
              sliver: SliverList(
                delegate: SliverChildListDelegate(_buildChildren(context)),
              ),
            ),
          ],
        );
      },
    );
  }

  List<Widget> _buildChildren(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return [
      SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) =>
                  BookingScreen(venueId: venue.id, venueTitle: venue.title),
            ),
          ),
          icon: const Icon(Icons.event_seat_outlined),
          label: Text(l10n.bookATable),
        ),
      ),
      const SizedBox(height: 20),
      if (venue.latitude != null && venue.longitude != null) ...[
        VenueLocationSection(
          latitude: venue.latitude!,
          longitude: venue.longitude!,
          addressLine: venue.addressLine,
          districtName: venue.districtName,
          venueTitle: venue.title,
        ),
        const SizedBox(height: 20),
      ] else if (venue.addressLine != null) ...[
        Row(
          children: [
            const Icon(Icons.location_on_outlined, size: 18),
            const SizedBox(width: 6),
            Expanded(child: Text(venue.addressLine!)),
          ],
        ),
        const SizedBox(height: 20),
      ],
      if (venue.whatsapp != null ||
          venue.instagramUrl != null ||
          venue.facebookUrl != null ||
          venue.telegramUrl != null ||
          venue.websiteUrl != null) ...[
        Text(
          'Socials',
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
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
                SizedBox(
                  height: 180,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: highlights.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 10),
                    itemBuilder: (context, index) {
                      return GestureDetector(
                        onTap: () {
                          HapticsService.tap();
                          _openGallery(context, highlights, index);
                        },
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: Hero(
                            tag: _mediaHeroTag(highlights[index].id),
                            child: Image.network(
                              highlights[index].url,
                              width: 220,
                              height: 180,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Container(
                                width: 220,
                                height: 180,
                                color: Colors.grey.shade300,
                                child: const Icon(Icons.broken_image_outlined),
                              ),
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
        },
        loading: () => const Padding(
          padding: EdgeInsets.only(top: 24),
          child: Center(child: CircularProgressIndicator()),
        ),
        error: (_, __) => const SizedBox.shrink(),
      ),
    ];
  }

  Widget _buildContactRow(BuildContext context, VenueDetail venue) {
    final actions = <Widget>[];

    if (venue.whatsapp != null) {
      actions.add(
        _ContactButton(
          icon: FontAwesomeIcons.whatsapp,
          label: 'WhatsApp',
          onTap: () => launchUrl(Uri.parse('https://wa.me/${venue.whatsapp}')),
        ),
      );
    }
    if (venue.instagramUrl != null) {
      actions.add(
        _ContactButton(
          icon: FontAwesomeIcons.instagram,
          label: 'Instagram',
          onTap: () => launchUrl(Uri.parse(venue.instagramUrl!)),
        ),
      );
    }
    if (venue.facebookUrl != null) {
      actions.add(
        _ContactButton(
          icon: FontAwesomeIcons.facebook,
          label: 'Facebook',
          onTap: () => launchUrl(Uri.parse(venue.facebookUrl!)),
        ),
      );
    }
    if (venue.telegramUrl != null) {
      actions.add(
        _ContactButton(
          icon: FontAwesomeIcons.telegram,
          label: 'Telegram',
          onTap: () => launchUrl(Uri.parse(venue.telegramUrl!)),
        ),
      );
    }
    if (venue.websiteUrl != null) {
      actions.add(
        _ContactButton(
          icon: FontAwesomeIcons.globe,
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
    Navigator.of(
      context,
    ).push(_galleryRoute(items: items, initialIndex: initialIndex));
  }
}

// ---------------------------------------------------------------------
// Menu tab
// ---------------------------------------------------------------------
class _MenuTab extends StatelessWidget {
  final AsyncValue<List<VenueMediaItem>> mediaAsync;

  const _MenuTab({required this.mediaAsync});

  @override
  Widget build(BuildContext context) {
    return Builder(
      builder: (context) {
        return mediaAsync.when(
          data: (mediaList) {
            final menuItems = mediaList
                .where((m) => m.category == 'menu')
                .toList();
            final foodItems = mediaList
                .where((m) => m.category == 'food')
                .toList();

            if (menuItems.isEmpty && foodItems.isEmpty) {
              return CustomScrollView(
                slivers: [
                  SliverOverlapInjector(
                    handle: NestedScrollView.sliverOverlapAbsorberHandleFor(
                      context,
                    ),
                  ),
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(child: Text('No menu or food photos yet')),
                  ),
                ],
              );
            }

            return CustomScrollView(
              slivers: [
                SliverOverlapInjector(
                  handle: NestedScrollView.sliverOverlapAbsorberHandleFor(
                    context,
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.all(20),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      if (menuItems.isNotEmpty) ...[
                        Text(
                          'Menu',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 10),
                        _PhotoGrid(items: menuItems),
                        const SizedBox(height: 24),
                      ],
                      if (foodItems.isNotEmpty) ...[
                        Text(
                          'Food',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 10),
                        _PhotoGrid(items: foodItems),
                      ],
                    ]),
                  ),
                ),
              ],
            );
          },
          loading: () => CustomScrollView(
            slivers: [
              SliverOverlapInjector(
                handle: NestedScrollView.sliverOverlapAbsorberHandleFor(
                  context,
                ),
              ),
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: CircularProgressIndicator()),
              ),
            ],
          ),
          error: (_, __) => CustomScrollView(
            slivers: [
              SliverOverlapInjector(
                handle: NestedScrollView.sliverOverlapAbsorberHandleFor(
                  context,
                ),
              ),
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: Text('Failed to load photos')),
              ),
            ],
          ),
        );
      },
    );
  }
}

// venue_detail_screen.dart — update _PhotoGrid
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
        final item = items[index];
        return GestureDetector(
          onTap: () {
            HapticsService.tap();
            Navigator.of(
              context,
            ).push(_galleryRoute(items: items, initialIndex: index));
          },
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Hero(
                  tag: _mediaHeroTag(item.id),
                  child: Image.network(
                    item.url,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      color: Colors.grey.shade300,
                      child: const Icon(Icons.broken_image_outlined),
                    ),
                  ),
                ),
                // venue_detail_screen.dart — replace the label block inside _PhotoGrid
                if (item.label != null && item.label!.isNotEmpty)
                  Positioned(
                    left: 8,
                    bottom: 8,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.55),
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
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------
// About tab
// ---------------------------------------------------------------------
class _AboutTab extends StatelessWidget {
  final VenueDetail venue;

  const _AboutTab({required this.venue});

  @override
  Widget build(BuildContext context) {
    return Builder(
      builder: (context) {
        return CustomScrollView(
          slivers: [
            SliverOverlapInjector(
              handle: NestedScrollView.sliverOverlapAbsorberHandleFor(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.all(20),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  if (venue.description != null &&
                      venue.description!.isNotEmpty)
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
                ]),
              ),
            ),
          ],
        );
      },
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
      icon: FaIcon(icon, size: 16),
      label: Text(label),
    );
  }
}

/// Shared between the Highlights strip and the Menu/food grid so a photo
/// tapped in either place has a unique tag to fly from — keyed by the
/// media row's id, which is unique across every grid on this screen.
String _mediaHeroTag(String mediaId) => 'venue-media-$mediaId';

/// Same treatment as [VenuePreviewPage]'s route (see venue_preview_page.dart):
/// the tapped photo flies into place via [Hero] while the backdrop blurs
/// and dims in over the transition instead of snapping in instantly.
/// Replaces the old [transparentRoute] use here, which had zero animation
/// by design — fine for a plain dialog, but a jarring instant-snap for a
/// photo the user just tapped.
Route<void> _galleryRoute({
  required List<VenueMediaItem> items,
  required int initialIndex,
}) {
  return PageRouteBuilder<void>(
    opaque: false,
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 380),
    reverseTransitionDuration: const Duration(milliseconds: 280),
    pageBuilder: (context, animation, secondaryAnimation) {
      return _FullscreenGallery(items: items, initialIndex: initialIndex);
    },
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return AnimatedBuilder(
        animation: curved,
        builder: (context, fadingChild) {
          return Stack(
            children: [
              Positioned.fill(
                child: BackdropFilter(
                  filter: ImageFilter.blur(
                    sigmaX: 20 * curved.value,
                    sigmaY: 20 * curved.value,
                  ),
                  child: Container(
                    color: Colors.black.withValues(alpha: 0.4 * curved.value),
                  ),
                ),
              ),
              fadingChild!,
            ],
          );
        },
        child: FadeTransition(opacity: curved, child: child),
      );
    },
  );
}

class _FullscreenGallery extends StatefulWidget {
  final List<VenueMediaItem> items;
  final int initialIndex;

  const _FullscreenGallery({required this.items, required this.initialIndex});

  @override
  State<_FullscreenGallery> createState() => _FullscreenGalleryState();
}

class _FullscreenGalleryState extends State<_FullscreenGallery> {
  late final PageController _pageController;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.of(context).pop(),
      behavior: HitTestBehavior.opaque,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        // No blur/dim layer here — _galleryRoute's transitionsBuilder owns
        // that (animated, growing in with the transition) so it isn't
        // doubled up with an always-on full-strength blur snapping in the
        // instant this widget itself fades in.
        body: Stack(
          children: [
            SafeArea(
              child: PageView.builder(
                controller: _pageController,
                itemCount: widget.items.length,
                itemBuilder: (context, index) {
                  return GestureDetector(
                    onTap: () {},
                    child: Center(
                      child: Hero(
                        tag: _mediaHeroTag(widget.items[index].id),
                        child: InteractiveViewer(
                          child: Image.network(
                            widget.items[index].url,
                            fit: BoxFit.contain,
                            errorBuilder: (_, __, ___) => const Icon(
                              Icons.broken_image_outlined,
                              color: Colors.white54,
                              size: 48,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: SafeArea(
                child: CircleAvatar(
                  backgroundColor: Colors.black.withValues(alpha: 0.5),
                  child: IconButton(
                    icon: const Icon(Icons.close, color: Colors.white),
                    onPressed: () => Navigator.of(context).pop(),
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
