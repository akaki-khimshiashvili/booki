// lib/core/widgets/venue_rating_badge.dart
import 'package:flutter/material.dart';

import 'liquid_glass.dart';
import '../../l10n/generated/app_localizations.dart';

const _kStarColor = Color(0xFFFFC107);

/// A venue's rating on its cover photo — amber star, average, and
/// (unless [compact]) the review count — in the same photo-glass badge
/// language as the price and closed badges. Venues nobody has rated yet
/// read "New" rather than a misleading "0.0".
class VenueRatingBadge extends StatelessWidget {
  final double ratingAvg;
  final int ratingCount;

  /// Drops the review count, for small tiles where space is tight.
  final bool compact;

  const VenueRatingBadge({
    super.key,
    required this.ratingAvg,
    required this.ratingCount,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final hasRatings = ratingCount > 0;

    return PhotoGlassBadge(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.star_rounded, size: 14, color: _kStarColor),
          const SizedBox(width: 3),
          Text(
            hasRatings
                ? ratingAvg.toStringAsFixed(1)
                : AppLocalizations.of(context)!.ratingNew,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              height: 1,
            ),
          ),
          if (hasRatings && !compact) ...[
            const SizedBox(width: 3),
            Text(
              '($ratingCount)',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.75),
                fontSize: 12,
                fontWeight: FontWeight.w500,
                height: 1,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// The same rating as an inline row for places that aren't drawn over a
/// photo (list rows next to a thumbnail), colored from the theme.
class VenueRatingInline extends StatelessWidget {
  final double ratingAvg;
  final int ratingCount;

  const VenueRatingInline({
    super.key,
    required this.ratingAvg,
    required this.ratingCount,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasRatings = ratingCount > 0;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.star_rounded, size: 14, color: _kStarColor),
        const SizedBox(width: 3),
        Flexible(
          child: Text(
            hasRatings
                ? '${ratingAvg.toStringAsFixed(1)} ($ratingCount)'
                : AppLocalizations.of(context)!.ratingNew,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w600,
              color: theme.colorScheme.onSurface,
            ),
          ),
        ),
      ],
    );
  }
}
