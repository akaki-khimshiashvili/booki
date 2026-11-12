// lib/features/booking/presentation/widgets/cart_review_sheet.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/cart_item.dart';
import '../providers/cart_provider.dart';
import '../../../../core/services/haptics_service.dart';
import '../../../../core/widgets/press_feedback.dart';
import '../../../../l10n/generated/app_localizations.dart';

/// Opens [venueId]'s current cart for review: every dish added from the
/// menu so far, with a quantity stepper on each line (so "2 carbonaras"
/// is adjusted right here rather than by tapping + on the menu row twice)
/// and a running total. Reused from both the menu's own cart button (see
/// venue_photo_sections.dart's _CartButton) and the booking sheet's "Add
/// food to your booking?" section (see seat_detail_sheet.dart) — same
/// cart either way, since both just read/write cartProvider(venueId).
///
/// Completes with true when the diner tapped "Done" (rather than swiping
/// the sheet away), so a caller can finish its own step too.
Future<bool?> showCartReviewSheet(
  BuildContext context, {
  required String venueId,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => CartReviewSheet(venueId: venueId),
  );
}

class CartReviewSheet extends ConsumerWidget {
  final String venueId;

  const CartReviewSheet({super.key, required this.venueId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    // Takes a dish out of the order (and says so) the moment the venue
    // marks it unavailable today.
    watchSoldOutDishes(ref, context, venueId);
    final cart = ref.watch(cartProvider(venueId));

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.yourOrderTitle,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 16),
            if (cart.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Text(
                  l10n.cartEmptyMessage,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              )
            else ...[
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.45,
                ),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: cart.length,
                  separatorBuilder: (_, _) => Divider(
                    height: 20,
                    color: colorScheme.outlineVariant.withValues(alpha: 0.5),
                  ),
                  itemBuilder: (context, index) =>
                      _CartLine(venueId: venueId, item: cart[index]),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(l10n.orderTotalLabel, style: theme.textTheme.titleSmall),
                  Text(
                    l10n.priceGel(cart.totalPrice.toStringAsFixed(2)),
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: FilledButton.styleFrom(
                minimumSize: const Size(double.infinity, 48),
              ),
              child: Text(l10n.cartDoneButton),
            ),
          ],
        ),
      ),
    );
  }
}

class _CartLine extends ConsumerWidget {
  final String venueId;
  final CartItem item;

  const _CartLine({required this.venueId, required this.item});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final notifier = ref.read(cartProvider(venueId).notifier);
    final dish = item.dish;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                dish.nameIn(Localizations.localeOf(context).languageCode),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (dish.price != null) ...[
                const SizedBox(height: 2),
                Text(
                  l10n.dishPriceEachLabel('${dish.price}'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 8),
        _QuantityStepper(
          quantity: item.quantity,
          onDecrement: () {
            HapticsService.tap();
            notifier.decrement(dish.id);
          },
          onIncrement: () {
            HapticsService.tap();
            notifier.increment(dish.id);
          },
        ),
      ],
    );
  }
}

/// Same -/+ stepper shape as [SeatDetailSheet]'s party-size control, so
/// "pick a quantity" reads consistently everywhere the app asks for one.
/// Decrementing below 1 removes the line (see CartNotifier.setQuantity)
/// rather than the button just disabling at 1, since removing a dish this
/// way is the expected gesture here (unlike party size, which can't go to
/// zero).
class _QuantityStepper extends StatelessWidget {
  final int quantity;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;

  const _QuantityStepper({
    required this.quantity,
    required this.onDecrement,
    required this.onIncrement,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        PressFeedback(
          child: IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: onDecrement,
            icon: Icon(
              quantity <= 1
                  ? Icons.delete_outline
                  : Icons.remove_circle_outline,
            ),
          ),
        ),
        SizedBox(
          width: 22,
          child: Text(
            '$quantity',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        PressFeedback(
          child: IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: onIncrement,
            icon: const Icon(Icons.add_circle_outline),
          ),
        ),
      ],
    );
  }
}
