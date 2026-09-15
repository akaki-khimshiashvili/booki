// lib/features/booking/presentation/providers/cart_provider.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/cart_item.dart';
import '../../../venues/data/venue_detail_model.dart';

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
        if (item.dish.id == dishId)
          item.copyWith(quantity: quantity)
        else
          item,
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

  void clear() => state = const [];
}
