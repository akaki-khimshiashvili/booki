// lib/features/favorites/presentation/widgets/favorite_venue_card.dart
import 'package:flutter/material.dart';
import '../../../../core/services/haptics_service.dart';
import '../../../../core/utils/open_status.dart';
import '../../../../core/utils/text_formatting.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../booking/presentation/screens/booking_screen.dart';
import '../../../venues/data/venue_model.dart';

const _priceTierLabels = {
  'budget': '\$',
  'moderate': '\$\$',
  'upscale': '\$\$\$',
  'luxury': '\$\$\$\$',
};

/// Favorites-specific venue card: the cover photo sits in a single themed
/// box with a "Book a table" action fused to the bottom of it, so saving a
/// place and reserving it are one tap apart. Closed venues stay tappable
/// (you can still view them) but their booking action is disabled and
/// swapped for a status row — [FavoritesScreen] is responsible for sorting
/// closed venues to the end of the list so open ones surface first.
class FavoriteVenueCard extends StatelessWidget {
  final Venue venue;
  final VoidCallback onTap;

  const FavoriteVenueCard({
    super.key,
    required this.venue,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context)!;
    final isOpen = venue.isOpen;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Material(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            InkWell(
              onTap: onTap,
              child: AspectRatio(
                aspectRatio: 16 / 10,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // Cover photo
                    venue.coverImageUrl != null
                        ? Image.network(
                            venue.coverImageUrl!,
                            fit: BoxFit.cover,
                            loadingBuilder: (context, child, progress) {
                              if (progress == null) return child;
                              return Container(
                                color: colorScheme.surfaceContainerHigh,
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

                    // Dim closed venues so open ones read as primary
                    if (!isOpen)
                      Positioned.fill(
                        child: Container(
                          color: Colors.black.withValues(alpha: 0.45),
                        ),
                      ),

                    // Price tier badge, top-right (only if set)
                    if (venue.priceTier != null)
                      Positioned(
                        top: 12,
                        right: 12,
                        child: _Pill(
                          label: _priceTierLabels[venue.priceTier] ?? '',
                        ),
                      ),

                    // Open/closed status chip, top-left
                    Positioned(
                      top: 12,
                      left: 12,
                      child: _StatusChip(isOpen: isOpen),
                    ),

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

            // Book a table — fused to the bottom of the same box so the
            // cover and the action read as one unit, not two stacked cards.
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: isOpen
                    ? () {
                        HapticsService.tap();
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => BookingScreen(
                              venueId: venue.id,
                              venueTitle: venue.title,
                            ),
                          ),
                        );
                      }
                    : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 14,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.event_seat_outlined,
                        size: 20,
                        color: isOpen
                            ? colorScheme.primary
                            : colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        isOpen
                            ? l10n.bookATable
                            : l10n.favoritesCardClosedLabel,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: isOpen
                              ? colorScheme.onSurface
                              : colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const Spacer(),
                      if (isOpen)
                        Icon(
                          Icons.arrow_forward_rounded,
                          size: 18,
                          color: colorScheme.onSurfaceVariant,
                        ),
                    ],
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

class _StatusChip extends StatelessWidget {
  final bool isOpen;

  const _StatusChip({required this.isOpen});

  @override
  Widget build(BuildContext context) {
    final info = getOpenStatusInfo(isOpen: isOpen);
    final color = isOpen ? const Color(0xFF34D399) : const Color(0xFFE85D5D);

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
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            info.label,
            style: const TextStyle(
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

class _Pill extends StatelessWidget {
  final String label;

  const _Pill({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
