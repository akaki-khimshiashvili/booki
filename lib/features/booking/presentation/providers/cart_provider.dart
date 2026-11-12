// lib/features/booking/presentation/providers/cart_provider.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/cart_item.dart';
import '../../../venues/data/venue_detail_model.dart';
import '../../../../l10n/generated/app_localizations.dart';
import 'booking_provider.dart';

/// One cart per venue -- a food order only ever rides along with a
/// booking at a single venue, so the cart is keyed by venueId rather than
/// being one global list. Deliberately NOT autoDispose: a diner bounces
/// between the menu sheet and the booking sheet while building an order
/// (see food_order_sheet.dart / seat_detail_sheet.dart), and losing the
/// cart every time one of those sheets closes would read as the app
/// randomly forgetting their order. Cleared explicitly once its items are
/// written to booking_items (see BookingRepository.saveBookingItems).
final cartProvider =
    StateNotifierProvider.family<CartNotifier, List<CartItem>, String>(
      (ref, venueId) => CartNotifier(),
    );

class CartNotifier extends StateNotifier<List<CartItem>> {
  CartNotifier() : super(const []);

  /// Adds [quantity] more of [dish] -- if it's already in the cart this
  /// tops up its quantity instead of creating a second line, so ordering
  /// the same dish twice (e.g. "2 carbonaras") is just tapping + twice.
  void add(VenueDish dish, {int quantity = 1}) {
    final index = state.indexWhere((item) => item.dish.id == dish.id);
    if (index == -1) {
      state = [...state, CartItem(dish: dish, quantity: quantity)];
      return;
    }
    final updated = [...state];
    updated[index] = updated[index].copyWith(
      quantity: updated[index].quantity + quantity,
    );
    state = updated;
  }

  /// Sets a dish's quantity directly (used by the cart review sheet's
  /// stepper); dropping to 0 or below removes the line entirely rather
  /// than leaving a dead zero-quantity row behind.
  void setQuantity(String dishId, int quantity) {
    if (quantity <= 0) {
      remove(dishId);
      return;
    }
    state = [
      for (final item in state)
        if (item.dish.id == dishId) item.copyWith(quantity: quantity) else item,
    ];
  }

  void increment(String dishId) {
    final item = state.firstWhere((i) => i.dish.id == dishId);
    setQuantity(dishId, item.quantity + 1);
  }

  void decrement(String dishId) {
    final item = state.firstWhere((i) => i.dish.id == dishId);
    setQuantity(dishId, item.quantity - 1);
  }

  void remove(String dishId) {
    state = state.where((item) => item.dish.id != dishId).toList();
  }

  /// Drops every line whose dish is in [dishIds]; returns the dropped
  /// lines so the caller can say which dishes went.
  List<CartItem> removeDishes(Set<String> dishIds) {
    final removed = [
      for (final item in state)
        if (dishIds.contains(item.dish.id)) item,
    ];
    if (removed.isNotEmpty) {
      state = [
        for (final item in state)
          if (!dishIds.contains(item.dish.id)) item,
      ];
    }
    return removed;
  }

  void clear() => state = const [];
}

/// Dish ids [venueId] has marked unavailable today, live -- see
/// BookingRepository.watchSoldOutDishIds. Empty while loading or if it
/// can't be read: the database still refuses a sold-out dish when the
/// order is sent (guard_booking_item), so the menu never needs to block
/// on this.
final soldOutDishIdsProvider = StreamProvider.family
    .autoDispose<Set<String>, String>((ref, venueId) {
      final repo = ref.watch(bookingRepositoryProvider);
      return repo.watchSoldOutDishIds(venueId);
    });

/// [soldOutDishIdsProvider]'s current value, and -- as a side effect --
/// keeps [venueId]'s cart clear of sold-out dishes: whenever the venue
/// switches a dish off, it's taken out of the cart and the diner is told.
/// Call from build() of every widget that shows the cart or the menu, so a
/// dish that sells out while the diner is looking at it can't stay in
/// their order. Several such widgets can be on screen at once; only the
/// first to react finds anything to remove, so the message shows once.
Set<String> watchSoldOutDishes(
  WidgetRef ref,
  BuildContext context,
  String venueId,
) {
  ref.listen<AsyncValue<Set<String>>>(soldOutDishIdsProvider(venueId), (
    _,
    next,
  ) {
    final ids = next.valueOrNull;
    if (ids == null || ids.isEmpty) return;
    final removed = ref.read(cartProvider(venueId).notifier).removeDishes(ids);
    if (removed.isEmpty || !context.mounted) return;
    final l10n = AppLocalizations.of(context)!;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(
          l10n.dishesRemovedFromCart(
            removed
                .map(
                  (item) => item.dish.nameIn(
                    Localizations.localeOf(context).languageCode,
                  ),
                )
                .join(', '),
          ),
        ),
      ),
    );
  });
  return ref.watch(soldOutDishIdsProvider(venueId)).valueOrNull ?? const {};
}
