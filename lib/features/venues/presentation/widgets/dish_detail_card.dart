// lib/features/venues/presentation/widgets/dish_detail_card.dart
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/venue_detail_model.dart';
import '../../../booking/presentation/providers/cart_provider.dart';
import '../../../../core/services/haptics_service.dart';
import '../../../../core/widgets/press_feedback.dart';
import '../../../../core/widgets/reveal_from_point.dart';
import '../../../../core/widgets/shimmer_box.dart';
import '../../../../l10n/generated/app_localizations.dart';

/// Opens the dish's own detail card, grown out of [origin] — the tapped
/// menu row's on-screen center — rather than sliding up as a bottom sheet.
/// See [showRevealFromPoint] for why: the card should visibly come from
/// the row the diner touched.
Future<void> showDishDetailCard(
  BuildContext context, {
  required String venueId,
  required VenueDish dish,
  required Offset origin,
}) {
  return showRevealFromPoint<void>(
    context: context,
    origin: origin,
    builder: (context) => DishDetailCard(venueId: venueId, dish: dish),
  );
}

/// A single dish, presented photo-first: the image is the whole point of
/// tapping through, so it leads full-bleed above everything else, with
/// the name, description, and the price/wait-time facts following underneath
/// — never the other way around (apple-design §16, craft: what earns top
/// billing is deliberate, not incidental). Ends with a quantity stepper and
/// an "Add to order" button — the natural place to decide "I want more
/// than one of this" once you've actually looked at the dish, rather than
/// only being able to add one at a time from the menu row's + button.
class DishDetailCard extends ConsumerStatefulWidget {
  final String venueId;
  final VenueDish dish;

  const DishDetailCard({super.key, required this.venueId, required this.dish});

  @override
  ConsumerState<DishDetailCard> createState() => _DishDetailCardState();
}

class _DishDetailCardState extends ConsumerState<DishDetailCard> {
  int _quantity = 1;

  void _add() {
    HapticsService.tap();
    ref
        .read(cartProvider(widget.venueId).notifier)
        .add(widget.dish, quantity: _quantity);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final dish = widget.dish;
    final lang = Localizations.localeOf(context).languageCode;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final photoUrl = dish.photoUrl;
    // Live: if the venue marks this dish unavailable while the card is
    // open, adding it stops working right here too.
    final soldOut =
        ref
            .watch(soldOutDishIdsProvider(widget.venueId))
            .valueOrNull
            ?.contains(dish.id) ??
        false;

    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Material(
              color: colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(24),
              clipBehavior: Clip.antiAlias,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Stack(
                    children: [
                      AspectRatio(
                        aspectRatio: 4 / 3,
                        child: photoUrl != null
                            ? Image(
                                image: CachedNetworkImageProvider(photoUrl),
                                fit: BoxFit.cover,
                                loadingBuilder: (context, child, progress) {
                                  if (progress == null) return child;
                                  return AppShimmer(
                                    child: Container(
                                      color: colorScheme.surfaceContainerHigh,
                                    ),
                                  );
                                },
                                errorBuilder: (_, _, _) =>
                                    _placeholder(colorScheme),
                              )
                            : _placeholder(colorScheme),
                      ),
                      Positioned(
                        top: 10,
                        right: 10,
                        child: PressFeedback(
                          child: CircleAvatar(
                            backgroundColor: Colors.black.withValues(
                              alpha: 0.5,
                            ),
                            child: IconButton(
                              icon: const Icon(
                                Icons.close,
                                color: Colors.white,
                                size: 20,
                              ),
                              onPressed: () => Navigator.of(context).pop(),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (dish.categoryName != null) ...[
                          Text(
                            dish.categoryName!.toUpperCase(),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colorScheme.primary,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.6,
                            ),
                          ),
                          const SizedBox(height: 6),
                        ],
                        Text(
                          dish.nameIn(lang),
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (dish.descriptionIn(lang)
                            case final description?) ...[
                          const SizedBox(height: 8),
                          Text(
                            description,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                              height: 1.4,
                            ),
                          ),
                        ],
                        if (dish.price != null ||
                            dish.avgPrepMinutes != null) ...[
                          const SizedBox(height: 16),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              if (dish.price != null)
                                _FactPill(
                                  icon: Icons.sell_outlined,
                                  label: AppLocalizations.of(
                                    context,
                                  )!.priceGel('${dish.price}'),
                                  emphasized: true,
                                ),
                              if (dish.avgPrepMinutes != null)
                                _FactPill(
                                  icon: Icons.schedule_outlined,
                                  label: AppLocalizations.of(
                                    context,
                                  )!.prepMinutes(dish.avgPrepMinutes!),
                                ),
                            ],
                          ),
                        ],
                        if (soldOut) ...[
                          const SizedBox(height: 16),
                          Text(
                            l10n.dishUnavailableToday,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colorScheme.error,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                        const SizedBox(height: 20),
                        Row(
                          children: [
                            Container(
                              decoration: BoxDecoration(
                                color: colorScheme.surfaceContainerHigh,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    onPressed: !soldOut && _quantity > 1
                                        ? () => setState(() => _quantity--)
                                        : null,
                                    icon: const Icon(
                                      Icons.remove_circle_outline,
                                    ),
                                  ),
                                  SizedBox(
                                    width: 22,
                                    child: Text(
                                      '$_quantity',
                                      textAlign: TextAlign.center,
                                      style: theme.textTheme.titleMedium,
                                    ),
                                  ),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    onPressed: soldOut
                                        ? null
                                        : () => setState(() => _quantity++),
                                    icon: const Icon(Icons.add_circle_outline),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: PressFeedback(
                                child: FilledButton.icon(
                                  onPressed: soldOut ? null : _add,
                                  icon: const Icon(
                                    Icons.add_shopping_cart_outlined,
                                    size: 18,
                                  ),
                                  label: Text(l10n.addToOrderButton),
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

  static Widget _placeholder(ColorScheme colorScheme) {
    return Container(
      color: colorScheme.surfaceContainerHigh,
      child: Icon(
        Icons.restaurant_outlined,
        size: 40,
        color: colorScheme.onSurfaceVariant,
      ),
    );
  }
}

/// Price and wait-time, as two small facts rather than plain trailing
/// text — [emphasized] gives price a filled, higher-contrast treatment so
/// it reads first among the two.
class _FactPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool emphasized;

  const _FactPill({
    required this.icon,
    required this.label,
    this.emphasized = false,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final color = emphasized ? colorScheme.onPrimary : colorScheme.onSurface;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: emphasized
            ? colorScheme.primary
            : colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}
