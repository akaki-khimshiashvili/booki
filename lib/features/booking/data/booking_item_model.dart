// lib/features/booking/data/booking_item_model.dart

/// One saved line of a booking's food order -- the server-side, persisted
/// counterpart to [CartItem] (see cart_item.dart), read back once a
/// booking actually has an order attached. dishName/unitPrice are a
/// snapshot taken when the order was placed (see the booking_items
/// migration), so this keeps showing what was actually ordered even if
/// the venue later edits or removes that dish from its live menu.
class BookingItem {
  final String id;
  final String bookingId;
  final String? dishId;
  final String dishName;
  final num? unitPrice;
  final int quantity;

  const BookingItem({
    required this.id,
    required this.bookingId,
    this.dishId,
    required this.dishName,
    this.unitPrice,
    required this.quantity,
  });

  double get lineTotal => (unitPrice ?? 0).toDouble() * quantity;

  factory BookingItem.fromJson(Map<String, dynamic> json) {
    return BookingItem(
      id: json['id'] as String,
      bookingId: json['booking_id'] as String,
      dishId: json['dish_id'] as String?,
      dishName: json['dish_name'] as String? ?? '',
      unitPrice: json['unit_price'] as num?,
      quantity: (json['quantity'] as num?)?.toInt() ?? 1,
    );
  }
}

extension BookingItemTotals on List<BookingItem> {
  int get totalQuantity => fold(0, (sum, item) => sum + item.quantity);
  double get totalPrice => fold(0.0, (sum, item) => sum + item.lineTotal);
}
