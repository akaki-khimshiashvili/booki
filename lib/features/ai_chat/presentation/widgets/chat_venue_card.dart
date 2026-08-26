// lib/features/ai_chat/presentation/widgets/chat_venue_card.dart
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/chat_models.dart';
import '../../../venues/presentation/widgets/directions_picker_sheet.dart';
import '../../../venues/presentation/widgets/venue_preview_page.dart';
import '../../../../core/providers/user_location_provider.dart';
import '../../../../core/services/distance_service.dart';
import '../../../../core/services/haptics_service.dart';
import '../../../../core/widgets/press_feedback.dart';
import '../../../../core/widgets/shimmer_box.dart';
import '../../../favorites/presentation/widgets/favorite_button.dart';

/// BookiAI's suggested-restaurant card — a portrait photo carousel tile,
/// closer to Apple Maps' place cards than a generic list row: the photo
/// carries the card, a frosted glass panel (not a flat gradient sticker)
/// holds the facts, and every affordance on it (favorite, directions)
/// shares one visual language — a translucent black glass circle with a
/// white glyph — instead of mismatched buttons competing for attention.
class ChatVenueCard extends ConsumerWidget {
  final RecommendedVenue venue;

  const ChatVenueCard({super.key, required this.venue});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userPositionAsync = ref.watch(userPositionProvider);
    final heroTag = 'venue-cover-${venue.id}';
    final hasLocation = venue.latitude != null && venue.longitude != null;

    return Padding(
      padding: const EdgeInsets.only(right: 12),
      child: PressFeedback(
        scale: 0.97,
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () {
              HapticsService.tap();
              openVenuePreview(context, venueId: venue.id, heroTag: heroTag);
            },
            child: SizedBox(
              width: 176,
              child: Stack(
                fit: StackFit.expand,
                children: [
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

                  // A softer, three-stop falloff instead of a blunt
                  // half-and-half gradient — the photo stays legible
                  // higher up, and only truly darkens where the glass
                  // panel below needs the contrast.
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: [0.4, 0.72, 1.0],
                        colors: [
                          Color(0x00000000),
                          Color(0x1F000000),
                          Color(0x59000000),
                        ],
                      ),
                    ),
                  ),

                  Positioned(
                    top: 8,
                    right: 8,
                    child: FavoriteButton(
                      venueId: venue.id,
                      diameter: 30,
                      iconSize: 16,
                    ),
                  ),

                  // Frosted glass facts panel — real translucency (a blur,
                  // not a flat dark fill standing in for one), the same
                  // "floating material" language as the app's nav bar and
                  // photo-grid labels (apple-design §12).
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: ClipRRect(
                      borderRadius: const BorderRadius.only(
                        bottomLeft: Radius.circular(20),
                        bottomRight: Radius.circular(20),
                      ),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
                          color: Colors.black.withValues(alpha: 0.28),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Expanded(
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
                                        fontWeight: FontWeight.w600,
                                        fontSize: 15,
                                        letterSpacing: -0.2,
                                        height: 1.15,
                                      ),
                                    ),
                                    if (hasLocation)
                                      userPositionAsync.when(
                                        data: (userPos) {
                                          final distance =
                                              DistanceService.distanceMeters(
                                                userLat: userPos?.latitude,
                                                userLng: userPos?.longitude,
                                                destLat: venue.latitude!,
                                                destLng: venue.longitude!,
                                              );
                                          if (distance == null) {
                                            return const SizedBox.shrink();
                                          }
                                          return Padding(
                                            padding: const EdgeInsets.only(
                                              top: 3,
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  Icons.near_me_rounded,
                                                  size: 11,
                                                  color: Colors.white
                                                      .withValues(alpha: 0.7),
                                                ),
                                                const SizedBox(width: 3),
                                                Text(
                                                  DistanceService.formatDistance(
                                                    distance,
                                                  ),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    color: Colors.white
                                                        .withValues(
                                                          alpha: 0.75,
                                                        ),
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w500,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          );
                                        },
                                        loading: () => const SizedBox.shrink(),
                                        error: (_, __) =>
                                            const SizedBox.shrink(),
                                      ),
                                  ],
                                ),
                              ),
                              if (hasLocation) ...[
                                const SizedBox(width: 6),
                                PressFeedback(
                                  scale: 0.9,
                                  child: SizedBox(
                                    width: 28,
                                    height: 28,
                                    child: CircleAvatar(
                                      backgroundColor: Colors.white.withValues(
                                        alpha: 0.18,
                                      ),
                                      child: IconButton(
                                        padding: EdgeInsets.zero,
                                        iconSize: 14,
                                        icon: const Icon(
                                          Icons.directions_rounded,
                                          color: Colors.white,
                                        ),
                                        onPressed: () {
                                          HapticsService.tap();
                                          showDirectionsPicker(
                                            context,
                                            destLat: venue.latitude!,
                                            destLng: venue.longitude!,
                                            venueTitle: venue.title,
                                          );
                                        },
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
