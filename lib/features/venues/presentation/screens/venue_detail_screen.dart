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
import '../widgets/fullscreen_gallery.dart';
import '../widgets/venue_photo_sections.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import '../../../../core/utils/cuisine_visuals.dart';
import '../../../../core/widgets/liquid_glass.dart';
import '../../../../core/widgets/open_status_badge.dart';
import '../../../../core/widgets/shimmer_box.dart';
import '../../../../core/services/haptics_service.dart';
import '../../../../core/widgets/press_feedback.dart';
import '../../../booking/presentation/screens/booking_screen.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../favorites/presentation/widgets/favorite_button.dart';

// Only the cover photo's own height — nothing text-dependent. The old
// single _VenueHeader bundled the title/rating/cuisine-pill text block
// into this same fixed-height sliver too, sized by a hand-tuned constant
// (335) that assumed one specific text scale and a short cuisine list.
// Any longer venue title/cuisine list, a bigger OS font-size setting, or
// just a different device's font metrics could all push that text block
// taller than its allotted space — a classic "RenderFlex overflowed by
// N pixels" bug that only shows up on some devices/settings, exactly
// because it depended on unrelated content instead of its own fixed
// content (a photo). Splitting them fixes the whole bug class instead of
// re-guessing a bigger magic number: the photo gets a real fixed-height
// sliver (safe, since a photo genuinely has one), and the text block
// becomes a plain SliverToBoxAdapter that sizes itself to whatever it
// actually contains, on any device, at any text scale, forever.
const double _kPhotoHeaderHeight = 220;

class VenueDetailScreen extends ConsumerWidget {
  final String venueId;

  // Set when this screen was reached by tapping a venue card that matched
  // a food-name search — jumps straight to the Menu tab with this text
  // already typed into its own search field, instead of landing on
  // Overview and making the diner search the menu all over again for
  // something they already found once (see CategoryVenuesScreen).
  final String? initialMenuSearch;

  const VenueDetailScreen({
    super.key,
    required this.venueId,
    this.initialMenuSearch,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detailAsync = ref.watch(venueDetailProvider(venueId));
    final mediaAsync = ref.watch(venueMediaProvider(venueId));
    final dishesAsync = ref.watch(venueDishesProvider(venueId));
    final openOnMenuTab =
        initialMenuSearch != null && initialMenuSearch!.isNotEmpty;

    return Scaffold(
      body: detailAsync.when(
        data: (venue) {
          return DefaultTabController(
            length: 3,
            initialIndex: openOnMenuTab ? 1 : 0,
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
                        expandedHeight: _kPhotoHeaderHeight,
                        backgroundColor: Theme.of(
                          context,
                        ).scaffoldBackgroundColor,
                        surfaceTintColor: Colors.transparent,
                        elevation: 0,
                        scrolledUnderElevation: 0,
                        flexibleSpace: FlexibleSpaceBar(
                          background: _VenuePhotoHeader(
                            venue: venue,
                            mediaAsync: mediaAsync,
                          ),
                        ),
                      ),
                    ),
                    // Title/status/rating/cuisine pills — naturally
                    // sized (no expandedHeight to overflow), shared
                    // across all three tabs the same way the photo is,
                    // via NestedScrollView's headerSliverBuilder.
                    SliverToBoxAdapter(child: _VenueInfoSection(venue: venue)),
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
                    _MenuTab(
                      venueId: venueId,
                      mediaAsync: mediaAsync,
                      dishesAsync: dishesAsync,
                      initialSearchQuery: initialMenuSearch,
                    ),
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
// Header photo — cover image + back/favorite buttons. Fixed height
// (_kPhotoHeaderHeight) is safe here specifically because nothing in
// this widget depends on text/font metrics.
// ---------------------------------------------------------------------
class _VenuePhotoHeader extends StatelessWidget {
  final VenueDetail venue;
  final AsyncValue<List<VenueMediaItem>> mediaAsync;

  const _VenuePhotoHeader({required this.venue, required this.mediaAsync});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: _kPhotoHeaderHeight,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          mediaAsync.when(
            data: (mediaList) {
              final cover = mediaList.isNotEmpty ? mediaList.first.url : null;
              return cover != null
                  ? Image.network(
                      cover,
                      fit: BoxFit.cover,
                      loadingBuilder: (context, child, progress) {
                        if (progress == null) return child;
                        return AppShimmer(
                          child: Container(color: Colors.grey.shade300),
                        );
                      },
                      errorBuilder: (context, error, stackTrace) => Container(
                        color: Colors.grey.shade300,
                        child: const Icon(Icons.image_not_supported_outlined),
                      ),
                    )
                  : Container(color: Colors.grey.shade300);
            },
            loading: () =>
                AppShimmer(child: Container(color: Colors.grey.shade200)),
            error: (error, stackTrace) =>
                Container(color: Colors.grey.shade300),
          ),
          Positioned(
            top: 8,
            left: 8,
            child: SafeArea(
              bottom: false,
              child: PressFeedback(
                child: CircleAvatar(
                  backgroundColor: Colors.black.withValues(alpha: 0.5),
                  child: IconButton(
                    icon: const Icon(Icons.arrow_back, color: Colors.white),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 8,
            right: 8,
            child: SafeArea(
              bottom: false,
              child: FavoriteButton(venueId: venue.id),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------
// Title/status/rating/cuisine pills, below the photo. No fixed height
// anywhere in here — it sizes to whatever it actually contains, so a
// long title, a big OS font-size setting, or a longer cuisine list can
// never overflow it the way the old fixed-height header could.
// ---------------------------------------------------------------------
class _VenueInfoSection extends StatelessWidget {
  final VenueDetail venue;

  const _VenueInfoSection({required this.venue});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            venue.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w500,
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
              // A long rating count ("12,345 reviews") on a narrow phone
              // is exactly the kind of content this Row used to have no
              // give for — 5 fixed-size star icons plus unbounded text
              // in a plain Row overflows horizontally the moment the
              // text is wider than what's left. Flexible + ellipsis lets
              // it shrink and truncate instead.
              Flexible(
                child: Text(
                  '${venue.ratingAvg.toStringAsFixed(1)} (${venue.ratingCount} reviews)',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            ],
          ),
          if (venue.cuisines.isNotEmpty) ...[
            const SizedBox(height: 8),
            _CuisinePillRow(cuisines: venue.cuisines),
          ],
        ],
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

/// The venue's cuisine tags, redesigned as the app's own glass pills
/// (icon + tint from [cuisineVisualFor], the same identity used for
/// cuisine chips everywhere else — filter sheets, the venue list's quick
/// filters) instead of a stock Material [Chip] with no icon or color.
/// `SingleChildScrollView` + `Row` — not a fixed-height `ListView` — so
/// the row sizes to its tallest pill naturally at any text scale instead
/// of clipping it. Purely a display of what the venue serves, so pills
/// aren't wrapped in [PressFeedback]/`InkWell` — nothing here is tappable
/// (a ripple that leads nowhere is a broken affordance, not a nicety).
class _CuisinePillRow extends StatelessWidget {
  final List<String> cuisines;

  const _CuisinePillRow({required this.cuisines});

  @override
  Widget build(BuildContext context) {
    // Caps how many pills render, so a venue tagged with a dozen
    // cuisines still reads as a quick scan, not a wall of pills.
    const maxCuisinesShown = 3;
    final shown = cuisines.take(maxCuisinesShown).toList();
    final remaining = cuisines.length - shown.length;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final cuisine in shown) ...[
            _CuisinePill(
              label: formatEnumLabel(cuisine),
              icon: cuisineVisualFor(cuisine).icon,
              iconColor: cuisineVisualFor(cuisine).tint,
            ),
            const SizedBox(width: 6),
          ],
          if (remaining > 0) _CuisinePill(label: '+$remaining more'),
        ],
      ),
    );
  }
}

class _CuisinePill extends StatelessWidget {
  final String label;
  final IconData? icon;
  final Color? iconColor;

  const _CuisinePill({required this.label, this.icon, this.iconColor});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return GlassSurface(
      borderRadius: BorderRadius.circular(999),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 14, color: iconColor ?? colorScheme.onSurface),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: TextStyle(
                color: colorScheme.onSurface,
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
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
        child: PressFeedback(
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
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w500),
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
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 180,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: highlights.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 10),
                    itemBuilder: (context, index) {
                      return PressFeedback(
                        scale: 0.97,
                        child: GestureDetector(
                          onTap: () {
                            HapticsService.tap();
                            _openGallery(context, highlights, index);
                          },
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: Hero(
                              tag: mediaHeroTag(highlights[index].id),
                              child: Image.network(
                                highlights[index].url,
                                width: 220,
                                height: 180,
                                fit: BoxFit.cover,
                                loadingBuilder: (context, child, progress) {
                                  if (progress == null) return child;
                                  return AppShimmer(
                                    child: Container(
                                      width: 220,
                                      height: 180,
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.surfaceContainerHigh,
                                    ),
                                  );
                                },
                                errorBuilder: (_, _, _) => Container(
                                  width: 220,
                                  height: 180,
                                  color: Colors.grey.shade300,
                                  child: const Icon(
                                    Icons.broken_image_outlined,
                                  ),
                                ),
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
        error: (_, _) => const SizedBox.shrink(),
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
    Navigator.of(context).push(
      galleryRoute(
        items: items.map((m) => GalleryPhoto(id: m.id, url: m.url)).toList(),
        initialIndex: initialIndex,
      ),
    );
  }
}

// ---------------------------------------------------------------------
// Menu tab
// ---------------------------------------------------------------------
class _MenuTab extends StatelessWidget {
  final String venueId;
  final AsyncValue<List<VenueMediaItem>> mediaAsync;
  final AsyncValue<List<VenueDish>> dishesAsync;
  final String? initialSearchQuery;

  const _MenuTab({
    required this.venueId,
    required this.mediaAsync,
    required this.dishesAsync,
    this.initialSearchQuery,
  });

  @override
  Widget build(BuildContext context) {
    return Builder(
      builder: (context) {
        return mediaAsync.when(
          data: (mediaList) {
            final menuItems = mediaList
                .where((m) => m.category == 'menu')
                .toList();

            if (menuItems.isEmpty) {
              return CustomScrollView(
                slivers: [
                  SliverOverlapInjector(
                    handle: NestedScrollView.sliverOverlapAbsorberHandleFor(
                      context,
                    ),
                  ),
                  // The real menu (venue_dishes — the same data behind the
                  // AI's own recommendations and budget math) can still be
                  // non-empty even when there are no raw menu/food photo
                  // uploads, so it's shown regardless of the branch below.
                  SliverToBoxAdapter(
                    child: FullMenuSection(
                      venueId: venueId,
                      dishesAsync: dishesAsync,
                      showSearch: true,
                      initialSearchQuery: initialSearchQuery,
                    ),
                  ),
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(child: Text('No menu photos yet')),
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
                SliverToBoxAdapter(
                  child: FullMenuSection(
                    venueId: venueId,
                    dishesAsync: dishesAsync,
                    showSearch: true,
                    initialSearchQuery: initialSearchQuery,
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
                              ?.copyWith(fontWeight: FontWeight.w500),
                        ),
                        const SizedBox(height: 4),
                        _PhotoGrid(items: menuItems),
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
          error: (_, _) => CustomScrollView(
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
        return PressFeedback(
          scale: 0.97,
          child: GestureDetector(
            onTap: () {
              HapticsService.tap();
              Navigator.of(context).push(
                galleryRoute(
                  items: items
                      .map((m) => GalleryPhoto(id: m.id, url: m.url))
                      .toList(),
                  initialIndex: index,
                ),
              );
            },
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
  final FaIconData icon;
  final String label;
  final VoidCallback onTap;

  const _ContactButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return PressFeedback(
      child: OutlinedButton.icon(
        onPressed: onTap,
        icon: FaIcon(icon, size: 16),
        label: Text(label),
      ),
    );
  }
}

// FullscreenGallery, galleryRoute, and mediaHeroTag now live in
// fullscreen_gallery.dart — shared with VenuePreviewPage's cover photo and
// menu grid (see venue_preview_page.dart) so both places open photos the
// same way instead of duplicating this animation twice.
