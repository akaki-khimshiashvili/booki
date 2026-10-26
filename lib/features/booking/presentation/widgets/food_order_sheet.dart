// lib/features/booking/presentation/widgets/food_order_sheet.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'cart_review_sheet.dart';
import '../../data/cart_item.dart';
import '../providers/cart_provider.dart';
import '../../../venues/presentation/providers/venue_detail_provider.dart';
import '../../../venues/presentation/widgets/venue_photo_sections.dart';
import '../../../../core/services/haptics_service.dart';
import '../../../../core/widgets/press_feedback.dart';
import '../../../../l10n/generated/app_localizations.dart';

/// Opens [venueId]'s menu (the same [FullMenuSection] shown on the venue's
/// own detail page) so a diner can add dishes to their booking without
/// leaving the booking sheet -- entered from [SeatDetailSheet]'s "Add food
/// to your booking?" prompt, which every seat-booking flow shares (both
/// the venue's own booking screen and the AI chat's suggested-seat card,
/// see suggested_seat_card.dart). Adding/removing dishes here just reads
/// and writes the same cartProvider(venueId) the menu's own + buttons and
/// cart badge use, so it's one cart no matter which door it was built
/// through.
Future<void> showFoodOrderSheet(
  BuildContext context, {
  required String venueId,
  required String venueTitle,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => FoodOrderSheet(venueId: venueId, venueTitle: venueTitle),
  );
}

class FoodOrderSheet extends ConsumerWidget {
  final String venueId;
  final String venueTitle;

  const FoodOrderSheet({
    super.key,
    required this.venueId,
    required this.venueTitle,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final dishesAsync = ref.watch(venueDishesProvider(venueId));
    final cart = ref.watch(cartProvider(venueId));

    // "Done" on the order, from either the bottom bar or the menu's bag
    // button, means done choosing food: close the menu too and land back
    // on the booking.
    void finish() {
      if (context.mounted) Navigator.of(context).pop();
    }

    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollController) {
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      venueTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                controller: scrollController,
                child: FullMenuSection(
                  venueId: venueId,
                  dishesAsync: dishesAsync,
                  showSearch: true,
                  onOrderDone: finish,
                ),
              ),
            ),
            if (cart.isNotEmpty)
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                  child: PressFeedback(
                    child: FilledButton(
                      onPressed: () async {
                        HapticsService.tap();
                        final done = await showCartReviewSheet(
                          context,
                          venueId: venueId,
                        );
                        if (done == true) finish();
                      },
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(double.infinity, 48),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(l10n.foodOrderCountLabel(cart.totalQuantity)),
                          Text(
                            l10n.viewOrderButton(
                              cart.totalPrice.toStringAsFixed(2),
                            ),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Small summary + "Add/edit food" entry point, shown inside the seat
/// booking sheet -- see seat_detail_sheet.dart. Reads the venue's cart
/// directly so it always reflects whatever showFoodOrderSheet last left
/// it as, without the booking sheet needing to track that itself.
class FoodOrderPrompt extends ConsumerWidget {
  final String venueId;
  final String venueTitle;

  const FoodOrderPrompt({
    super.key,
    required this.venueId,
    required this.venueTitle,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    // The booking sheet's own view of the order: drop anything the venue
    // marks unavailable while the diner is still picking a seat/time.
    watchSoldOutDishes(ref, context, venueId);
    final cart = ref.watch(cartProvider(venueId));

    void open() {
      HapticsService.tap();
      showFoodOrderSheet(context, venueId: venueId, venueTitle: venueTitle);
    }

    if (cart.isEmpty) {
      return SizedBox(
        width: double.infinity,
        child: PressFeedback(
          child: OutlinedButton.icon(
            onPressed: open,
            icon: const Icon(Icons.restaurant_menu_outlined, size: 18),
            label: Text(l10n.addDishesFromMenuButton),
          ),
        ),
      );
    }

    return PressFeedback(
      child: Material(
        color: colorScheme.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: open,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Icon(
                  Icons.restaurant_menu_outlined,
                  size: 18,
                  color: colorScheme.primary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    l10n.foodOrderSummaryLabel(
                      cart.totalQuantity,
                      cart.totalPrice.toStringAsFixed(2),
                    ),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: colorScheme.primary,
                    ),
                  ),
                ),
                Text(
                  l10n.editFoodOrderButton,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.primary,
                    fontWeight: FontWeight.w600,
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
