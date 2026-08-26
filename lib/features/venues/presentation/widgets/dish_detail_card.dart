// lib/features/venues/presentation/widgets/dish_detail_card.dart
import 'package:flutter/material.dart';
import '../../data/venue_detail_model.dart';
import '../../../../core/widgets/press_feedback.dart';
import '../../../../core/widgets/reveal_from_point.dart';
import '../../../../core/widgets/shimmer_box.dart';

/// Opens the dish's own detail card, grown out of [origin] — the tapped
/// menu row's on-screen center — rather than sliding up as a bottom sheet.
/// See [showRevealFromPoint] for why: the card should visibly come from
/// the row the diner touched.
Future<void> showDishDetailCard(
  BuildContext context, {
  required VenueDish dish,
  required Offset origin,
}) {
  return showRevealFromPoint<void>(
    context: context,
    origin: origin,
    builder: (context) => DishDetailCard(dish: dish),
  );
}

/// A single dish, presented photo-first: the image is the whole point of
/// tapping through, so it leads full-bleed above everything else, with
/// the name, description, and the price/wait-time facts following underneath
/// — never the other way around (apple-design §16, craft: what earns top
/// billing is deliberate, not incidental).
class DishDetailCard extends StatelessWidget {
  final VenueDish dish;

  const DishDetailCard({super.key, required this.dish});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final photoUrl = dish.photoUrl;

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
                            ? Image.network(
                                photoUrl,
                                fit: BoxFit.cover,
                                loadingBuilder: (context, child, progress) {
                                  if (progress == null) return child;
                                  return AppShimmer(
                                    child: Container(
                                      color: colorScheme.surfaceContainerHigh,
                                    ),
                                  );
                                },
                                errorBuilder: (_, __, ___) =>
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
                          dish.name,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (dish.description != null &&
                            dish.description!.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            dish.description!,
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
                                  label: '${dish.price} GEL',
                                  emphasized: true,
                                ),
                              if (dish.avgPrepMinutes != null)
                                _FactPill(
                                  icon: Icons.schedule_outlined,
                                  label: '~${dish.avgPrepMinutes} min',
                                ),
                            ],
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
