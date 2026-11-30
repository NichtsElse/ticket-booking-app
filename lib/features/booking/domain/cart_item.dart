import 'package:flutter/foundation.dart';

/// Model item keranjang belanja.
class CartItem {
  final String eventId;
  final String eventName;
  final String ticketTypeId;
  final String ticketTypeName;
  final double price;
  final int quantity;
  final DateTime eventDate;
  final String eventLocation;
  final List<String>? seatNumbers;
  final String? eventBannerUrl;

  const CartItem({
    required this.eventId,
    required this.eventName,
    required this.ticketTypeId,
    required this.ticketTypeName,
    required this.price,
    required this.quantity,
    required this.eventDate,
    required this.eventLocation,
    this.seatNumbers,
    this.eventBannerUrl,
  });

  double get subtotal => price * quantity;

  CartItem copyWith({
    String? eventId,
    String? eventName,
    String? ticketTypeId,
    String? ticketTypeName,
    double? price,
    int? quantity,
    DateTime? eventDate,
    String? eventLocation,
    List<String>? seatNumbers,
    String? eventBannerUrl,
    bool clearSeatNumbers = false,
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
      seatNumbers:
          clearSeatNumbers ? null : (seatNumbers ?? this.seatNumbers),
      eventBannerUrl: eventBannerUrl ?? this.eventBannerUrl,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CartItem &&
          runtimeType == other.runtimeType &&
          eventId == other.eventId &&
          eventName == other.eventName &&
          ticketTypeId == other.ticketTypeId &&
          ticketTypeName == other.ticketTypeName &&
          price == other.price &&
          quantity == other.quantity &&
          eventDate == other.eventDate &&
          eventLocation == other.eventLocation &&
          listEquals(seatNumbers, other.seatNumbers) &&
          eventBannerUrl == other.eventBannerUrl;

  @override
  int get hashCode => Object.hash(
        eventId,
        eventName,
        ticketTypeId,
        ticketTypeName,
        price,
        quantity,
        eventDate,
        eventLocation,
        seatNumbers == null ? null : Object.hashAll(seatNumbers!),
        eventBannerUrl,
      );

  @override
  String toString() =>
      'CartItem(eventId: $eventId, ticketTypeId: $ticketTypeId, '
      'ticketTypeName: $ticketTypeName, quantity: $quantity, price: $price, '
      'seats: $seatNumbers)';
}
