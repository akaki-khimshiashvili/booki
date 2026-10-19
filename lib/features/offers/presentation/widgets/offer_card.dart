// lib/features/offers/presentation/widgets/offer_card.dart
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../../../core/widgets/liquid_glass.dart';
import '../../../../core/widgets/press_feedback.dart';
import '../../../../core/widgets/shimmer_box.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../providers/offer_filter_provider.dart';

class OfferCard extends StatelessWidget {
  final OfferListItem item;
  final VoidCallback onTap;

  const OfferCard({super.key, required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final offer = item.offer;
    final l10n = AppLocalizations.of(context)!;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      // Feedback starts the instant a finger lands, not on release
      // (apple-design §1) — same dip weight as the venue card it mirrors.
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
                  offer.displayImageUrl != null
                      ? Image(
                          image: CachedNetworkImageProvider(
                            offer.displayImageUrl!,
                          ),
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
                                  Icons.local_offer_outlined,
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                        )
                      : Container(
                          color: colorScheme.surfaceContainerHigh,
                          child: Icon(
                            Icons.local_offer_outlined,
                            size: 40,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),

                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: const [0.35, 1.0],
                        colors: [
                          Colors.black.withValues(alpha: 0),
                          Colors.black.withValues(alpha: 0.78),
                        ],
                      ),
                    ),
                  ),

                  // Urgency badge leads (top-left) — an offer about to
                  // expire is the single most actionable fact on the card,
                  // so it gets the same prime badge slot the venue card
                  // gives its "Closed" status. "New" only shows when the
                  // offer isn't also ending soon, so the card never argues
                  // with itself about what to highlight first.
                  if (offer.isEndingSoon)
                    Positioned(
                      top: 12,
                      left: 12,
                      child: _EndingSoonBadge(
                        daysUntilEnd: offer.daysUntilEnd,
                        l10n: l10n,
                      ),
                    )
                  else if (offer.isNew)
                    Positioned(top: 12, left: 12, child: _NewBadge(l10n: l10n)),

                  if (item.distanceMeters != null &&
                      item.distanceMeters!.isFinite)
                    Positioned(
                      top: 12,
                      right: 12,
                      child: _DistanceBadge(
                        meters: item.distanceMeters!,
                        l10n: l10n,
                      ),
                    ),

                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 14,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          offer.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Icon(
                              Icons.storefront_rounded,
                              size: 13,
                              color: Colors.white.withValues(alpha: 0.85),
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                [
                                  offer.venueTitle,
                                  if (offer.venueDistrictName != null)
                                    offer.venueDistrictName!,
                                ].join(' • '),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: Colors.white.withValues(alpha: 0.85),
                                ),
                              ),
                            ),
                          ],
                        ),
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

class _EndingSoonBadge extends StatelessWidget {
  final int daysUntilEnd;
  final AppLocalizations l10n;

  const _EndingSoonBadge({required this.daysUntilEnd, required this.l10n});

  @override
  Widget build(BuildContext context) {
    final label = daysUntilEnd <= 0
        ? l10n.offersEndsToday
        : daysUntilEnd == 1
        ? l10n.offersEndsTomorrow
        : l10n.offersDaysLeft(daysUntilEnd);

    return PhotoGlassBadge(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.schedule_rounded,
            size: 13,
            color: Color(0xFFE85D5D),
          ),
          const SizedBox(width: 6),
          Text(
            label,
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

class _NewBadge extends StatelessWidget {
  final AppLocalizations l10n;

  const _NewBadge({required this.l10n});

  @override
  Widget build(BuildContext context) {
    return PhotoGlassBadge(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.auto_awesome_rounded,
            size: 13,
            color: Color(0xFF34D399),
          ),
          const SizedBox(width: 6),
          Text(
            l10n.offersNewBadge,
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

class _DistanceBadge extends StatelessWidget {
  final double meters;
  final AppLocalizations l10n;

  const _DistanceBadge({required this.meters, required this.l10n});

  @override
  Widget build(BuildContext context) {
    final label = meters < 1000
        ? l10n.offersDistanceMeters(meters.round())
        : l10n.offersDistanceKm((meters / 1000).toStringAsFixed(1));

    return PhotoGlassBadge(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.near_me_rounded, size: 13, color: Colors.white),
          const SizedBox(width: 6),
          Text(
            label,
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
