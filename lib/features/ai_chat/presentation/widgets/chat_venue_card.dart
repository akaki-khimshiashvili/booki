// lib/features/ai_chat/presentation/widgets/chat_venue_card.dart
import 'package:flutter/material.dart';
import '../../data/chat_models.dart';
import '../../../venues/presentation/widgets/directions_picker_sheet.dart';

class ChatVenueCard extends StatelessWidget {
  final RecommendedVenue venue;

  const ChatVenueCard({super.key, required this.venue});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 160,
      margin: const EdgeInsets.only(right: 10),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(16)),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Cover photo fills the entire card
          venue.coverImageUrl != null
              ? Image.network(
                  venue.coverImageUrl!,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    color: Colors.grey.shade300,
                    child: const Icon(Icons.storefront_outlined),
                  ),
                )
              : Container(
                  color: Colors.grey.shade300,
                  child: const Icon(Icons.storefront_outlined),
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
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                if (venue.latitude != null && venue.longitude != null) ...[
                  const SizedBox(height: 6),
                  GestureDetector(
                    onTap: () => showDirectionsPicker(
                      context,
                      destLat: venue.latitude!,
                      destLng: venue.longitude!,
                      venueTitle: venue.title,
                    ),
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
    );
  }
}
