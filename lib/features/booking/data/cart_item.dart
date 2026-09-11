// lib/features/booking/data/cart_item.dart
import '../../venues/data/venue_detail_model.dart';

/// One line in a diner's food order for a venue -- a menu dish plus how
/// many of it they want. Held client-side only (see cartProvider) while
/// the diner is still building the order; written to booking_items and
/// cleared once it rides along with an actual booking.
class CartItem {
  final VenueDish dish;
  final int quantity;

  const CartItem({required this.dish, required this.quantity});

  double get lineTotal => (dish.price ?? 0).toDouble() * quantity;

  CartItem copyWith({int? quantity}) =>
      CartItem(dish: dish, quantity: quantity ?? this.quantity);
}

/// Cart-wide totals, used by the menu's cart badge/footer and the review
/// sheet -- kept as an extension rather than a wrapper class so a cart is
/// just the `List<CartItem>` the provider already exposes.
extension CartTotals on List<CartItem> {
  int get totalQuantity => fold(0, (sum, item) => sum + item.quantity);
  double get totalPrice => fold(0.0, (sum, item) => sum + item.lineTotal);
}
