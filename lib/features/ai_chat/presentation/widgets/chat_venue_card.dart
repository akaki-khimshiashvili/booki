// lib/features/ai_chat/presentation/widgets/chat_venue_card.dart
import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/chat_models.dart';
import '../../../booking/presentation/screens/booking_screen.dart';
import '../../../venues/presentation/widgets/directions_picker_sheet.dart';
import '../../../venues/presentation/widgets/venue_preview_page.dart';
import '../../../../core/providers/user_location_provider.dart';
import '../../../../core/services/distance_service.dart';
import '../../../../core/services/haptics_service.dart';
import '../../../../core/widgets/press_feedback.dart';
import '../../../../core/widgets/shimmer_box.dart';
import '../../../../core/widgets/venue_rating_badge.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../favorites/presentation/widgets/favorite_button.dart';

/// Lets the chat screen take over the card's Book button: inside Booki AI it
/// opens the booking form (so Booki AI finds the table from the diner's
/// answers) instead of jumping straight to the seat map.
class ChatBookingScope extends InheritedWidget {
  final void Function(String venueId, String venueTitle) onBook;

  const ChatBookingScope({
    super.key,
    required this.onBook,
    required super.child,
  });

  static ChatBookingScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ChatBookingScope>();

  @override
  bool updateShouldNotify(ChatBookingScope oldWidget) =>
      onBook != oldWidget.onBook;
}

/// BookiAI's suggested-restaurant card — stretched full bubble width, one
/// per recommended venue, sitting right under that venue's own paragraph
/// in the reply (see [buildChatMessageSegments]) rather than in a detached
/// horizontal strip. The photo carries the card, a frosted glass panel
/// (not a flat gradient sticker) holds the facts, and every affordance on
/// it (favorite, book, directions) shares one translucent glass material —
/// book gets a bigger labeled pill since it's the point of the card,
/// directions stays a small icon circle — instead of mismatched buttons
/// competing for attention.
class ChatVenueCard extends ConsumerWidget {
  final RecommendedVenue venue;

  const ChatVenueCard({super.key, required this.venue});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userPositionAsync = ref.watch(userPositionProvider);
    final l10n = AppLocalizations.of(context)!;
    final heroTag = 'venue-cover-${venue.id}';
    final hasLocation = venue.latitude != null && venue.longitude != null;

    return PressFeedback(
      scale: 0.98,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            HapticsService.tap();
            openVenuePreview(context, venueId: venue.id, heroTag: heroTag);
          },
          child: AspectRatio(
            // A landscape banner, not the old portrait carousel tile —
            // matches the app's other full-width venue cards now that this
            // stretches across the whole bubble instead of sitting in a
            // scrollable row.
            aspectRatio: 4 / 3,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Hero(
                  tag: heroTag,
                  child: venue.coverImageUrl != null
                      ? Image(
                          image: CachedNetworkImageProvider(
                            venue.coverImageUrl!,
                          ),
                          fit: BoxFit.cover,
                          loadingBuilder: (context, child, progress) {
                            if (progress == null) return child;
                            return AppShimmer(
                              child: Container(color: Colors.grey.shade300),
                            );
                          },
                          errorBuilder: (_, _, _) => Container(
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

                if (venue.ratingAvg != null && venue.ratingCount != null)
                  Positioned(
                    top: 10,
                    left: 10,
                    child: VenueRatingBadge(
                      ratingAvg: venue.ratingAvg!,
                      ratingCount: venue.ratingCount!,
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
                                                color: Colors.white.withValues(
                                                  alpha: 0.7,
                                                ),
                                              ),
                                              const SizedBox(width: 3),
                                              Text(
                                                DistanceService.formatDistance(
                                                  AppLocalizations.of(context)!,
                                                  distance,
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  color: Colors.white
                                                      .withValues(alpha: 0.75),
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                            ],
                                          ),
                                        );
                                      },
                                      loading: () => const SizedBox.shrink(),
                                      error: (_, _) => const SizedBox.shrink(),
                                    ),
                                ],
                              ),
                            ),
                            // Booking is the reason this card exists, so it
                            // gets the bigger, labeled pill — not just a
                            // glyph a diner has to guess at. Directions (a
                            // secondary, "get there" affordance) stays a
                            // plain icon circle after it, same glass
                            // language, smaller weight.
                            const SizedBox(width: 8),
                            _GlassButton(
                              icon: Icons.event_seat_rounded,
                              label: l10n.bookButtonLabel,
                              tooltip: l10n.bookATable,
                              onTap: () {
                                HapticsService.tap();
                                final scope = ChatBookingScope.maybeOf(context);
                                if (scope != null) {
                                  scope.onBook(venue.id, venue.title);
                                  return;
                                }
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => BookingScreen(
                                      venueId: venue.id,
                                      venueTitle: venue.title,
                                    ),
                                  ),
                                );
                              },
                            ),
                            if (hasLocation) ...[
                              const SizedBox(width: 6),
                              _GlassButton(
                                icon: Icons.directions_rounded,
                                tooltip: l10n.directionsTooltip,
                                onTap: () {
                                  HapticsService.tap();
                                  showDirectionsPicker(
                                    context,
                                    destLat: venue.latitude!,
                                    destLng: venue.longitude!,
                                    venueTitle: venue.title,
                                  );
                                },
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
    );
  }
}

/// The one shared affordance language for every glyph action on the card's
/// glass panel (favorite excluded — it keeps its own dedicated widget) —
/// translucent white-on-black glass, so book and directions read as
/// siblings sharing one material. With a [label] it grows into a bigger
/// pill (book — the primary action, worth spelling out); without one it
/// stays a compact icon-only circle (directions — a lighter, secondary
/// affordance that doesn't need its own word to be understood).
class _GlassButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final String? label;

  const _GlassButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.label,
  });

  @override
  Widget build(BuildContext context) {
    final hasLabel = label != null;
    return Tooltip(
      message: tooltip,
      child: PressFeedback(
        scale: 0.94,
        child: Material(
          color: Colors.white.withValues(alpha: 0.18),
          shape: hasLabel
              ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))
              : const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Container(
              height: 34,
              width: hasLabel ? null : 34,
              padding: hasLabel
                  ? const EdgeInsets.symmetric(horizontal: 14)
                  : EdgeInsets.zero,
              alignment: Alignment.center,
              child: hasLabel
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(icon, size: 17, color: Colors.white),
                        const SizedBox(width: 6),
                        Text(
                          label!,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    )
                  : Icon(icon, size: 15, color: Colors.white),
            ),
          ),
        ),
      ),
    );
  }
}
