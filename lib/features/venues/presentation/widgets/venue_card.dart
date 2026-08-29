// lib/features/venues/presentation/widgets/venue_card.dart
import 'package:flutter/material.dart';
import '../../data/venue_detail_model.dart';
import '../../data/venue_model.dart';
import '../../../../core/utils/text_formatting.dart';
import '../../../../core/widgets/liquid_glass.dart';
import '../../../../core/widgets/press_feedback.dart';
import '../../../../core/widgets/shimmer_box.dart';
import '../../../../l10n/generated/app_localizations.dart';

// Price tier as an ordinal 1-4 (rather than a rendered "$$$" string) so it
// can drive a level indicator instead of stacked glyphs.
const _priceTierLevels = {
  'budget': 1,
  'moderate': 2,
  'upscale': 3,
  'luxury': 4,
};

// How many matched-dish badges show before the rest collapse into a
// "+N more" chip — enough to prove the match without the photo's bottom
// text block turning into a second menu.
const _kMaxMatchedDishesShown = 2;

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
  // Non-empty only when this venue matched an active food-name search via
  // one or more dishes on its menu rather than (or in addition to) its
  // own title — see VenueListItem. Surfaces *which* dishes it found,
  // right on the photo.
  final List<VenueDishMatch> matchedDishes;

  const VenueCard({
    super.key,
    required this.venue,
    required this.onTap,
    this.matchedDishes = const [],
  });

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
                        // Leads the text block, not trails it — this is
                        // *why* the card is in these results at all, so
                        // it reads before the venue's own name (same
                        // narrative a "matches your search" cue anywhere
                        // else uses: reason first, then the result).
                        if (matchedDishes.isNotEmpty) ...[
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final dish in matchedDishes.take(
                                _kMaxMatchedDishesShown,
                              ))
                                _MatchedDishBadge(dish: dish),
                              if (matchedDishes.length >
                                  _kMaxMatchedDishesShown)
                                _MoreDishesBadge(
                                  count:
                                      matchedDishes.length -
                                      _kMaxMatchedDishesShown,
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                        ],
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
    return const PhotoGlassBadge(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _StatusDot(color: Color(0xFFE85D5D)),
          SizedBox(width: 6),
          Text(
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

/// Surfaces the specific dish that matched a food-name search, right on
/// the card's own photo — a round thumbnail of the dish (when it has one)
/// plus its name, in the same photo-glass language as the price/closed
/// badges. Searching "khinkali" doesn't just quietly pull in venues that
/// happen to serve it; this shows *which* khinkali it found.
class _MatchedDishBadge extends StatelessWidget {
  final VenueDishMatch dish;

  const _MatchedDishBadge({required this.dish});

  @override
  Widget build(BuildContext context) {
    final photoUrl = dish.photoUrl;

    return PhotoGlassBadge(
      padding: const EdgeInsets.only(left: 4, right: 12, top: 4, bottom: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipOval(
            child: SizedBox(
              width: 24,
              height: 24,
              child: photoUrl != null
                  ? Image.network(
                      photoUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) =>
                          const _DishFallbackIcon(),
                    )
                  : const _DishFallbackIcon(),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              dish.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The overflow chip for a search that matched more dishes at this venue
/// than the card has room to show individually — "khinkali" matching
/// three dishes shows two [_MatchedDishBadge]s plus this "+1 more"
/// instead of either cramming a third badge in or silently dropping it.
class _MoreDishesBadge extends StatelessWidget {
  final int count;

  const _MoreDishesBadge({required this.count});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return PhotoGlassBadge(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Text(
        l10n.venueCardMoreDishes(count),
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _DishFallbackIcon extends StatelessWidget {
  const _DishFallbackIcon();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white.withValues(alpha: 0.16),
      alignment: Alignment.center,
      child: const Icon(
        Icons.restaurant_rounded,
        size: 13,
        color: Colors.white,
      ),
    );
  }
}

class _StatusDot extends StatelessWidget {
  final Color color;

  const _StatusDot({required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 6,
      height: 6,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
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
    return PhotoGlassBadge(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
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
