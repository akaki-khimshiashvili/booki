// lib/features/venues/presentation/widgets/venue_card.dart
import 'package:flutter/material.dart';
import '../../data/venue_model.dart';
import '../../../../core/utils/text_formatting.dart';
import '../../../../core/widgets/press_feedback.dart';
import '../../../../core/widgets/shimmer_box.dart';

// Price tier as an ordinal 1-4 (rather than a rendered "$$$" string) so it
// can drive a level indicator instead of stacked glyphs.
const _priceTierLevels = {
  'budget': 1,
  'moderate': 2,
  'upscale': 3,
  'luxury': 4,
};

// Desaturates the cover photo for closed venues — a quieter, more editorial
// "unavailable" cue than blacking the image out entirely. Identity matrix
// is the neutral no-op used for open venues so both branches share one
// ColorFiltered subtree instead of conditionally inserting/removing it.
const _identityMatrix = <double>[
  1, 0, 0, 0, 0, //
  0, 1, 0, 0, 0, //
  0, 0, 1, 0, 0, //
  0, 0, 0, 1, 0, //
];
const _greyscaleMatrix = <double>[
  0.2126, 0.7152, 0.0722, 0, 0, //
  0.2126, 0.7152, 0.0722, 0, 0, //
  0.2126, 0.7152, 0.0722, 0, 0, //
  0, 0, 0, 1, 0, //
];

class VenueCard extends StatelessWidget {
  final Venue venue;
  final VoidCallback onTap;

  const VenueCard({super.key, required this.venue, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      // Feedback starts the instant a finger lands on the card, not on
      // release (apple-design §1) — a subtle dip on top of the existing
      // ripple, scaled gently since this is a large photo card, not a chip.
      child: PressFeedback(
        scale: 0.985,
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: AspectRatio(
              aspectRatio: 4 / 3,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // Background image — desaturated when the venue is closed
                  ColorFiltered(
                    colorFilter: ColorFilter.matrix(
                      venue.isOpen ? _identityMatrix : _greyscaleMatrix,
                    ),
                    child: venue.coverImageUrl != null
                        ? Image.network(
                            venue.coverImageUrl!,
                            fit: BoxFit.cover,
                            loadingBuilder: (context, child, progress) {
                              if (progress == null) return child;
                              return AppShimmer(
                                child: Container(
                                  color: colorScheme.surfaceContainerHigh,
                                ),
                              );
                            },
                            errorBuilder: (context, error, stackTrace) =>
                                Container(
                                  color: colorScheme.surfaceContainerHigh,
                                  child: Icon(
                                    Icons.image_not_supported_outlined,
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                          )
                        : Container(
                            color: colorScheme.surfaceContainerHigh,
                            child: Icon(
                              Icons.storefront_outlined,
                              size: 40,
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                  ),

                  // Gradient scrim for text legibility
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: const [0.4, 1.0],
                        colors: [
                          Colors.black.withValues(alpha: 0),
                          Colors.black.withValues(alpha: 0.75),
                        ],
                      ),
                    ),
                  ),

                  // Light, even dim over the desaturated photo when closed —
                  // reads as "unavailable", not a blackout.
                  if (!venue.isOpen)
                    Positioned.fill(
                      child: Container(
                        color: Colors.black.withValues(alpha: 0.3),
                      ),
                    ),

                  // Price tier badge, top-right (only if set)
                  if (venue.priceTier != null)
                    Positioned(
                      top: 12,
                      right: 12,
                      child: _PriceBadge(
                        level: _priceTierLevels[venue.priceTier] ?? 1,
                      ),
                    ),

                  // Closed status, top-left — small glass chip matching the
                  // rest of the card's badge language, in the app's actual
                  // "closed" red rather than the open-state green.
                  if (!venue.isOpen)
                    const Positioned(top: 12, left: 12, child: _ClosedBadge()),

                  // Text content, bottom
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 14,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          venue.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        if (venue.cuisines.isNotEmpty ||
                            venue.districtName != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            [
                              if (venue.cuisines.isNotEmpty)
                                venue.cuisines
                                    .take(2)
                                    .map(formatEnumLabel)
                                    .join(' · '),
                              if (venue.districtName != null)
                                venue.districtName!,
                            ].join(' • '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: Colors.white.withValues(alpha: 0.85),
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
      ),
    );
  }
}

class _RatingBadge extends StatelessWidget {
  final double rating;
  final int count;

  const _RatingBadge({required this.rating, required this.count});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.star_rounded, size: 15, color: Color(0xFF34D399)),
          const SizedBox(width: 4),
          Text(
            rating > 0 ? rating.toStringAsFixed(1) : 'New',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (count > 0) ...[
            const SizedBox(width: 3),
            Text(
              '($count)',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.75),
                fontSize: 11,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ClosedBadge extends StatelessWidget {
  const _ClosedBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF1D1D20).withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: const BoxDecoration(
              color: Color(0xFFE85D5D),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          const Text(
            'Closed',
            style: TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

// Price tier as a single "$" glyph plus 4 equal-size dots (filled up to the
// tier), in place of a repeated "$$$$" string. Ascending bars were tried
// first and read as a wifi/signal-strength icon — uniform dots read as a
// level scale instead, echoing the open/closed status dot used elsewhere
// on this same card.
class _PriceBadge extends StatelessWidget {
  final int level; // 1-4

  const _PriceBadge({required this.level});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            '\$',
            style: TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              height: 1,
            ),
          ),
          const SizedBox(width: 6),
          Row(
            children: List.generate(4, (i) {
              final filled = i < level;
              return Container(
                margin: EdgeInsets.only(left: i == 0 ? 0 : 3),
                width: 5,
                height: 5,
                decoration: BoxDecoration(
                  color: filled
                      ? Colors.white
                      : Colors.white.withValues(alpha: 0.3),
                  shape: BoxShape.circle,
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}
