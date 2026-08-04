// lib/features/venues/presentation/widgets/venue_preview_page.dart
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/venue_detail_provider.dart';
import '../../data/venue_detail_model.dart';
import '../screens/venue_detail_screen.dart';
import '../../../../core/utils/text_formatting.dart';
import '../../../booking/presentation/screens/booking_screen.dart';
import '../../../../l10n/generated/app_localizations.dart';

/// Pushes [VenuePreviewPage] with a custom transition: the venue's cover
/// photo (tagged [heroTag] on both ends) flies from wherever it was tapped
/// into an inset, rounded panel, while the previous screen blurs and dims
/// behind it — never a plain, edge-to-edge fullscreen page.
void openVenuePreview(
  BuildContext context, {
  required String venueId,
  required String heroTag,
}) {
  Navigator.of(
    context,
  ).push(_venuePreviewRoute(venueId: venueId, heroTag: heroTag));
}

Route<void> _venuePreviewRoute({
  required String venueId,
  required String heroTag,
}) {
  return PageRouteBuilder<void>(
    opaque: false,
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 380),
    reverseTransitionDuration: const Duration(milliseconds: 280),
    pageBuilder: (context, animation, secondaryAnimation) {
      return VenuePreviewPage(
        venueId: venueId,
        heroTag: heroTag,
        onClose: () => Navigator.of(context).pop(),
      );
    },
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return Stack(
        children: [
          GestureDetector(
            onTap: () => Navigator.of(context).maybePop(),
            child: AnimatedBuilder(
              animation: curved,
              builder: (context, _) => BackdropFilter(
                filter: ImageFilter.blur(
                  sigmaX: 16 * curved.value,
                  sigmaY: 16 * curved.value,
                ),
                child: Container(
                  color: Colors.black.withValues(alpha: 0.45 * curved.value),
                ),
              ),
            ),
          ),
          FadeTransition(opacity: curved, child: child),
        ],
      );
    },
  );
}

/// Destination page for [ChatVenueCard]'s expand-from-tap-point animation.
/// Renders as an inset, rounded panel (never edge-to-edge) so the blurred
/// backdrop from [_venuePreviewRoute] stays visible around it.
class VenuePreviewPage extends ConsumerWidget {
  final String venueId;
  final String heroTag;
  final VoidCallback onClose;

  const VenuePreviewPage({
    super.key,
    required this.venueId,
    required this.heroTag,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detailAsync = ref.watch(venueDetailProvider(venueId));
    final mediaAsync = ref.watch(venueMediaProvider(venueId));

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Material(
            color: Theme.of(context).scaffoldBackgroundColor,
            child: Stack(
              children: [
                detailAsync.when(
                  data: (venue) => _PreviewContent(
                    venue: venue,
                    mediaAsync: mediaAsync,
                    heroTag: heroTag,
                  ),
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (err, _) =>
                      Center(child: Text('Failed to load venue: $err')),
                ),
                Positioned(
                  top: 12,
                  left: 12,
                  child: CircleAvatar(
                    backgroundColor: Colors.black.withValues(alpha: 0.5),
                    child: IconButton(
                      icon: const Icon(Icons.close, color: Colors.white),
                      onPressed: onClose,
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

class _PreviewContent extends StatelessWidget {
  final VenueDetail venue;
  final AsyncValue<List<VenueMediaItem>> mediaAsync;
  final String heroTag;

  const _PreviewContent({
    required this.venue,
    required this.mediaAsync,
    required this.heroTag,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        _CoverPhoto(mediaAsync: mediaAsync, heroTag: heroTag),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: Column(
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
              Row(
                children: [
                  ..._buildStars(venue.ratingAvg),
                  const SizedBox(width: 6),
                  Text(
                    '${venue.ratingAvg.toStringAsFixed(1)} (${venue.ratingCount})',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
              if (venue.addressLine != null) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.location_on_outlined, size: 16),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        venue.addressLine!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ],
              if (venue.cuisines.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: venue.cuisines
                      .take(4)
                      .map(
                        (c) => Chip(
                          label: Text(formatEnumLabel(c)),
                          visualDensity: VisualDensity.compact,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                        ),
                      )
                      .toList(),
                ),
              ],
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
          child: Text(
            'Menu',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: _MenuGrid(mediaAsync: mediaAsync),
        ),
        const SizedBox(height: 20),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            children: [
              FilledButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => BookingScreen(
                      venueId: venue.id,
                      venueTitle: venue.title,
                    ),
                  ),
                ),
                icon: const Icon(Icons.event_seat_outlined),
                label: Text(l10n.bookATable),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => VenueDetailScreen(venueId: venue.id),
                  ),
                ),
                child: Text(l10n.seeFullDetails),
              ),
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> _buildStars(double rating) {
    final rounded = rating.round().clamp(0, 5);
    return List.generate(
      5,
      (i) => Icon(
        i < rounded ? Icons.star : Icons.star_border,
        size: 14,
        color: Colors.amber,
      ),
    );
  }
}

class _CoverPhoto extends StatelessWidget {
  final AsyncValue<List<VenueMediaItem>> mediaAsync;
  final String heroTag;

  const _CoverPhoto({required this.mediaAsync, required this.heroTag});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 220,
      width: double.infinity,
      child: Hero(
        tag: heroTag,
        child: mediaAsync.when(
          data: (mediaList) {
            VenueMediaItem? cover;
            if (mediaList.isNotEmpty) {
              cover = mediaList.firstWhere(
                (m) => m.category == 'exterior' || m.category == 'interior',
                orElse: () => mediaList.first,
              );
            }
            return cover != null
                ? Image.network(
                    cover.url,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      color: Colors.grey.shade300,
                      child: const Icon(Icons.image_not_supported_outlined),
                    ),
                  )
                : Container(color: Colors.grey.shade300);
          },
          loading: () => Container(color: Colors.grey.shade200),
          error: (_, __) => Container(color: Colors.grey.shade300),
        ),
      ),
    );
  }
}

class _MenuGrid extends StatelessWidget {
  final AsyncValue<List<VenueMediaItem>> mediaAsync;

  const _MenuGrid({required this.mediaAsync});

  @override
  Widget build(BuildContext context) {
    return mediaAsync.when(
      data: (mediaList) {
        final menuItems = mediaList
            .where((m) => m.category == 'menu' || m.category == 'food')
            .toList();
        if (menuItems.isEmpty) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'No menu photos yet',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          );
        }
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: menuItems.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
            childAspectRatio: 1,
          ),
          itemBuilder: (context, index) {
            final item = menuItems[index];
            return ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.network(
                    item.url,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      color: Colors.grey.shade300,
                      child: const Icon(Icons.broken_image_outlined),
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
            );
          },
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
