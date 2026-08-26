// lib/features/ai_chat/presentation/widgets/chat_venue_card.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/chat_models.dart';
import '../../../venues/presentation/widgets/directions_picker_sheet.dart';
import '../../../venues/presentation/widgets/venue_preview_page.dart';
import '../../../../core/providers/user_location_provider.dart';
import '../../../../core/services/distance_service.dart';
import '../../../../core/services/haptics_service.dart';
import '../../../../core/widgets/shimmer_box.dart';
import '../../../favorites/presentation/widgets/favorite_button.dart';

class ChatVenueCard extends ConsumerWidget {
  final RecommendedVenue venue;

  const ChatVenueCard({super.key, required this.venue});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userPositionAsync = ref.watch(userPositionProvider);
    final heroTag = 'venue-cover-${venue.id}';
    return Padding(
      padding: const EdgeInsets.only(right: 10),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            HapticsService.tap();
            openVenuePreview(context, venueId: venue.id, heroTag: heroTag);
          },
          child: SizedBox(
            width: 220,
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Cover photo fills the entire card
                Hero(
                  tag: heroTag,
                  child: venue.coverImageUrl != null
                      ? Image.network(
                          venue.coverImageUrl!,
                          fit: BoxFit.cover,
                          loadingBuilder: (context, child, progress) {
                            if (progress == null) return child;
                            return AppShimmer(
                              child: Container(color: Colors.grey.shade300),
                            );
                          },
                          errorBuilder: (_, __, ___) => Container(
                            color: Colors.grey.shade300,
                            child: const Icon(Icons.storefront_outlined),
                          ),
                        )
                      : Container(
                          color: Colors.grey.shade300,
                          child: const Icon(Icons.storefront_outlined),
                        ),
                ),

                // Gradient scrim so the title stays legible over any photo
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: const [0.5, 1.0],
                      colors: [
                        Colors.black.withValues(alpha: 0),
                        Colors.black.withValues(alpha: 0.75),
                      ],
                    ),
                  ),
                ),

                Positioned(
                  top: 6,
                  right: 6,
                  child: FavoriteButton(
                    venueId: venue.id,
                    diameter: 30,
                    iconSize: 16,
                  ),
                ),

                // Title + directions button, overlaid at the bottom
                Positioned(
                  left: 10,
                  right: 10,
                  bottom: 8,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        venue.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w500,
                          fontSize: 13,
                        ),
                      ),
                      if (venue.latitude != null && venue.longitude != null)
                        userPositionAsync.when(
                          data: (userPos) {
                            final distance = DistanceService.distanceMeters(
                              userLat: userPos?.latitude,
                              userLng: userPos?.longitude,
                              destLat: venue.latitude!,
                              destLng: venue.longitude!,
                            );
                            if (distance == null)
                              return const SizedBox.shrink();
                            return Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(
                                DistanceService.formatDistance(distance),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.85),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            );
                          },
                          loading: () => const SizedBox.shrink(),
                          error: (_, __) => const SizedBox.shrink(),
                        ),
                      if (venue.latitude != null &&
                          venue.longitude != null) ...[
                        const SizedBox(height: 6),
                        GestureDetector(
                          onTap: () {
                            HapticsService.tap();
                            showDirectionsPicker(
                              context,
                              destLat: venue.latitude!,
                              destLng: venue.longitude!,
                              venueTitle: venue.title,
                            );
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.9),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: const [
                                Icon(
                                  Icons.directions_outlined,
                                  size: 12,
                                  color: Colors.black87,
                                ),
                                SizedBox(width: 4),
                                Text(
                                  'Directions',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.black87,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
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
