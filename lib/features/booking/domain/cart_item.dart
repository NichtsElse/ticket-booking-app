/// Model item keranjang belanja.
///
/// Menyimpan informasi tiket yang dipilih pengguna sebelum checkout.
///
/// Requirements: 4.5, 4.6, 4.7
class CartItem {
  final String eventId;
  final String eventName;
  final String ticketTypeId;
  final String ticketTypeName;
  final double price;
  final int quantity;
  final DateTime eventDate;
  final String eventLocation;

  const CartItem({
    required this.eventId,
    required this.eventName,
    required this.ticketTypeId,
    required this.ticketTypeName,
    required this.price,
    required this.quantity,
    required this.eventDate,
    required this.eventLocation,
  });

  /// Total harga untuk item ini (price × quantity).
  double get subtotal => price * quantity;

  /// Membuat salinan dengan nilai yang diperbarui.
  CartItem copyWith({
    String? eventId,
    String? eventName,
    String? ticketTypeId,
    String? ticketTypeName,
    double? price,
    int? quantity,
    DateTime? eventDate,
    String? eventLocation,
  }) {
    return CartItem(
      eventId: eventId ?? this.eventId,
      eventName: eventName ?? this.eventName,
      ticketTypeId: ticketTypeId ?? this.ticketTypeId,
      ticketTypeName: ticketTypeName ?? this.ticketTypeName,
      price: price ?? this.price,
      quantity: quantity ?? this.quantity,
      eventDate: eventDate ?? this.eventDate,
      eventLocation: eventLocation ?? this.eventLocation,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CartItem &&
          runtimeType == other.runtimeType &&
          eventId == other.eventId &&
          ticketTypeId == other.ticketTypeId;

  @override
  int get hashCode => Object.hash(eventId, ticketTypeId);

  @override
  String toString() =>
      'CartItem(eventId: $eventId, ticketTypeId: $ticketTypeId, '
      'ticketTypeName: $ticketTypeName, quantity: $quantity, price: $price)';
}
