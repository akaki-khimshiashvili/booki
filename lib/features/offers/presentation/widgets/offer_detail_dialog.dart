// lib/features/offers/presentation/widgets/offer_detail_dialog.dart
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/utils/html_text.dart';
import '../../../../core/widgets/liquid_glass.dart';
import '../../../../core/widgets/shimmer_box.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../ai_chat/presentation/book_with_ai.dart';
import '../../../venues/presentation/screens/venue_detail_screen.dart';
import '../../data/offer_model.dart';
import '../../../../core/utils/open_status.dart';

/// The offer card's tap destination — a centered popup "window", not a
/// bottom sheet, so it reads as its own focused moment rather than an
/// extension of the list sliding up (apple-design §7: a modal that isn't
/// anchored to one edge of the screen stays centered, unlike an
/// edge-anchored sheet). Opens showing just what's needed to decide
/// whether this offer matters — its headline, the restaurant, and how
/// long it's still valid — then expands in place to the full start/end
/// window and description on a second tap, instead of dumping every field
/// on the diner at once.
class OfferDetailDialog extends StatefulWidget {
  final Offer offer;

  const OfferDetailDialog({super.key, required this.offer});

  static Future<void> show(BuildContext context, Offer offer) {
    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: Colors.black.withValues(alpha: 0.55),
      transitionDuration: const Duration(milliseconds: 240),
      pageBuilder: (context, animation, secondaryAnimation) =>
          OfferDetailDialog(offer: offer),
      transitionBuilder: (context, animation, secondaryAnimation, child) {
        // Entrance only — never animate from scale(0) (emil-design-eng),
        // and a modal's transform origin stays centered rather than
        // anchored to whichever card was tapped (apple-design §7).
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeIn,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.92, end: 1).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  @override
  State<OfferDetailDialog> createState() => _OfferDetailDialogState();
}

class _OfferDetailDialogState extends State<OfferDetailDialog> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context)!;
    final offer = widget.offer;

    final expirationLabel = offer.daysUntilEnd <= 0
        ? l10n.offersEndsToday
        : offer.daysUntilEnd == 1
        ? l10n.offersEndsTomorrow
        : l10n.offersDaysLeft(offer.daysUntilEnd);
    final description = offer.descriptionHtml != null
        ? stripHtmlToText(offer.descriptionHtml!)
        : null;
    final categoryButton = _categoryButtonFor(offer.venuePrimaryCategory, l10n);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 420,
          maxHeight: MediaQuery.of(context).size.height * 0.85,
        ),
        child: Material(
          color: colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(24),
          clipBehavior: Clip.antiAlias,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Stack(
                  children: [
                    AspectRatio(
                      aspectRatio: 16 / 9,
                      child: offer.displayImageUrl != null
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
                    ),
                    Positioned(
                      top: 10,
                      right: 10,
                      child: GlassIconButton(
                        size: 34,
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        offer.title,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(
                            Icons.storefront_rounded,
                            size: 15,
                            color: colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              [
                                offer.venueTitle,
                                if (offer.venueDistrictName != null)
                                  offer.venueDistrictName!,
                              ].join(' • '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (description != null && description.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text(
                          description,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colorScheme.onSurface,
                            height: 1.4,
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      _ExpirationChip(
                        label: expirationLabel,
                        urgent: offer.isEndingSoon,
                      ),
                      const SizedBox(height: 16),
                      _DetailsToggle(
                        expanded: _expanded,
                        l10n: l10n,
                        onTap: () => setState(() => _expanded = !_expanded),
                      ),
                      AnimatedCrossFade(
                        duration: const Duration(milliseconds: 220),
                        sizeCurve: Curves.easeOutCubic,
                        firstCurve: Curves.easeOut,
                        secondCurve: Curves.easeIn,
                        crossFadeState: _expanded
                            ? CrossFadeState.showSecond
                            : CrossFadeState.showFirst,
                        firstChild: const SizedBox(width: double.infinity),
                        secondChild: _DetailsSection(offer: offer, l10n: l10n),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 50,
                              child: OutlinedButton.icon(
                                onPressed: () {
                                  Navigator.of(context).pop();
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => VenueDetailScreen(
                                        venueId: offer.venueId,
                                      ),
                                    ),
                                  );
                                },
                                icon: Icon(categoryButton.icon, size: 18),
                                label: Text(
                                  categoryButton.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: colorScheme.onSurface,
                                  side: BorderSide(color: colorScheme.outline),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(25),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: GlassButton(
                              height: 50,
                              onPressed: () {
                                // The dialog's own context goes away with
                                // it, so the form opens from the navigator's.
                                final navigator = Navigator.of(context);
                                navigator.pop();
                                bookTableWithAi(
                                  navigator.context,
                                  venueId: offer.venueId,
                                  venueTitle: offer.venueTitle,
                                );
                              },
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(
                                    Icons.event_seat_outlined,
                                    size: 18,
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      l10n.bookATable,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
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
    );
  }
}

class _ExpirationChip extends StatelessWidget {
  final String label;
  final bool urgent;

  const _ExpirationChip({required this.label, required this.urgent});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final color = urgent ? const Color(0xFFE85D5D) : colorScheme.primary;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.schedule_rounded, size: 14, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// The tappable affordance that expands/collapses [_DetailsSection] — a
/// chevron that flips in place rather than a bare unlabeled tap target, so
/// it reads as a familiar disclosure control (apple-design §16 —
/// familiarity: a control should look like what it does).
class _DetailsToggle extends StatelessWidget {
  final bool expanded;
  final AppLocalizations l10n;
  final VoidCallback onTap;

  const _DetailsToggle({
    required this.expanded,
    required this.l10n,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Text(
              expanded ? l10n.offersHideDetails : l10n.offersSeeDetails,
              style: TextStyle(
                color: colorScheme.primary,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
            const SizedBox(width: 4),
            AnimatedRotation(
              turns: expanded ? 0.5 : 0,
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOut,
              child: Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 18,
                color: colorScheme.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Just the start/end window — the offer's own description already shows
/// unconditionally above (right below the venue/location row), so this
/// disclosure only ever needs to add the two dates a diner doesn't need
/// at a glance but might want to check (apple-design §16 — simplicity:
/// show the common path first, put exactly one thing one level deeper).
class _DetailsSection extends StatelessWidget {
  final Offer offer;
  final AppLocalizations l10n;

  const _DetailsSection({required this.offer, required this.l10n});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _InfoRow(
            icon: Icons.play_circle_outline_rounded,
            label: l10n.offersStartsLabel,
            value: _formatDateTime(
              l10n,
              offer.startDate,
              offer.displayStartTime,
            ),
          ),
          const SizedBox(height: 10),
          _InfoRow(
            icon: Icons.stop_circle_outlined,
            label: l10n.offersEndsLabel,
            value: _formatDateTime(l10n, offer.endDate, offer.displayEndTime),
          ),
        ],
      ),
    );
  }
}

String _formatDateTime(AppLocalizations l10n, DateTime date, String? time) {
  final dateLabel = DateFormat('d MMM y', l10n.localeName).format(date);
  return time != null
      ? '$dateLabel · ${formatClockTime(l10n, time)}'
      : dateLabel;
}

/// The venue-page button reads as what the place actually is — "Cafe",
/// "Restaurant", etc. — instead of a generic "See full details", so its
/// label doubles as a preview of what's on the other side of the tap
/// (apple-design §16 — direct, specific labels beat safe generic ones).
/// Falls back to the generic label for any category without a dedicated
/// one rather than guessing.
({String label, IconData icon}) _categoryButtonFor(
  String? primaryCategory,
  AppLocalizations l10n,
) {
  switch (primaryCategory) {
    case 'restaurant':
      return (
        label: l10n.offersCategoryButtonRestaurant,
        icon: Icons.restaurant_outlined,
      );
    case 'cafe':
      return (
        label: l10n.offersCategoryButtonCafe,
        icon: Icons.local_cafe_outlined,
      );
    case 'bar':
      return (
        label: l10n.offersCategoryButtonBar,
        icon: Icons.local_bar_outlined,
      );
    case 'fast_food':
      return (
        label: l10n.offersCategoryButtonFastFood,
        icon: Icons.fastfood_outlined,
      );
    case 'bakery':
      return (
        label: l10n.offersCategoryButtonBakery,
        icon: Icons.bakery_dining_outlined,
      );
    case 'gaming_hub':
      return (
        label: l10n.offersCategoryButtonGamingHub,
        icon: Icons.sports_esports_outlined,
      );
    default:
      return (label: l10n.seeFullDetails, icon: Icons.storefront_outlined);
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: colorScheme.onSurfaceVariant),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            Text(
              value,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
