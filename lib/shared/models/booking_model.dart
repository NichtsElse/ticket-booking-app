import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import 'enums.dart';
import 'firestore_parse_utils.dart';

/// Model data untuk pemesanan tiket.
/// Koleksi Firestore: `bookings/{bookingId}`
class BookingModel {
  final String id;
  final String userId;
  final String eventId;
  final String eventName;
  final DateTime? eventDate;
  final String? eventLocation;
  final String? eventBannerUrl;
  final String ticketTypeId;
  final String ticketTypeName;
  final int quantity;
  final double pricePerTicket;
  final double serviceFee;
  final double totalAmount;
  final BookingStatus status;
  final List<String> ticketCodes;
  final List<String>? seatNumbers;
  final String ordererName;
  final String ordererEmail;
  final String ordererPhone;
  final String? paymentMethod;
  final DateTime createdAt;
  final DateTime? expiresAt;
  final DateTime? paidAt;
  final DateTime? cancelledAt;

  const BookingModel({
    required this.id,
    required this.userId,
    required this.eventId,
    required this.eventName,
    this.eventDate,
    this.eventLocation,
    this.eventBannerUrl,
    required this.ticketTypeId,
    required this.ticketTypeName,
    required this.quantity,
    required this.pricePerTicket,
    required this.serviceFee,
    required this.totalAmount,
    required this.status,
    this.ticketCodes = const [],
    this.seatNumbers,
    required this.ordererName,
    required this.ordererEmail,
    required this.ordererPhone,
    this.paymentMethod,
    required this.createdAt,
    this.expiresAt,
    this.paidAt,
    this.cancelledAt,
  });

  bool get isExpired =>
      expiresAt != null && DateTime.now().isAfter(expiresAt!);

  factory BookingModel.fromFirestore(DocumentSnapshot doc) {
    final data = (doc.data() as Map<String, dynamic>?) ?? <String, dynamic>{};
    return BookingModel.fromMap(data, id: doc.id);
  }

  factory BookingModel.fromMap(Map<String, dynamic> data, {String? id}) {
    return BookingModel(
      id: id ?? (data['id'] as String? ?? ''),
      userId: (data['userId'] as String?) ?? '',
      eventId: (data['eventId'] as String?) ?? '',
      eventName: (data['eventName'] as String?) ?? '',
      eventDate: parseNullableDateTime(data['eventDate']),
      eventLocation: data['eventLocation'] as String?,
      eventBannerUrl: data['eventBannerUrl'] as String?,
      ticketTypeId: (data['ticketTypeId'] as String?) ?? '',
      ticketTypeName: (data['ticketTypeName'] as String?) ?? '',
      quantity: (data['quantity'] as num?)?.toInt() ?? 1,
      pricePerTicket: (data['pricePerTicket'] as num?)?.toDouble() ?? 0.0,
      serviceFee: (data['serviceFee'] as num?)?.toDouble() ?? 0.0,
      totalAmount: (data['totalAmount'] as num?)?.toDouble() ?? 0.0,
      status: BookingStatusExtension.fromString(
        (data['status'] as String?) ?? 'menunggu_pembayaran',
      ),
      ticketCodes: List<String>.from(
        (data['ticketCodes'] as List<dynamic>?) ?? const [],
      ),
      seatNumbers: data['seatNumbers'] != null
          ? List<String>.from(data['seatNumbers'] as List<dynamic>)
          : null,
      ordererName: (data['ordererName'] as String?) ?? '',
      ordererEmail: (data['ordererEmail'] as String?) ?? '',
      ordererPhone: (data['ordererPhone'] as String?) ?? '',
      paymentMethod: data['paymentMethod'] as String?,
      createdAt: parseDateTime(data['createdAt']),
      expiresAt: parseNullableDateTime(data['expiresAt']),
      paidAt: parseNullableDateTime(data['paidAt']),
      cancelledAt: parseNullableDateTime(data['cancelledAt']),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'userId': userId,
      'eventId': eventId,
      'eventName': eventName,
      'eventDate': eventDate != null ? Timestamp.fromDate(eventDate!) : null,
      'eventLocation': eventLocation,
      'eventBannerUrl': eventBannerUrl,
      'ticketTypeId': ticketTypeId,
      'ticketTypeName': ticketTypeName,
      'quantity': quantity,
      'pricePerTicket': pricePerTicket,
      'serviceFee': serviceFee,
      'totalAmount': totalAmount,
      'status': status.value,
      'ticketCodes': ticketCodes,
      'seatNumbers': seatNumbers,
      'ordererName': ordererName,
      'ordererEmail': ordererEmail,
      'ordererPhone': ordererPhone,
      'paymentMethod': paymentMethod,
      'createdAt': Timestamp.fromDate(createdAt),
      'expiresAt': expiresAt != null ? Timestamp.fromDate(expiresAt!) : null,
      'paidAt': paidAt != null ? Timestamp.fromDate(paidAt!) : null,
      'cancelledAt':
          cancelledAt != null ? Timestamp.fromDate(cancelledAt!) : null,
    };
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'eventId': eventId,
      'eventName': eventName,
      'eventDate': eventDate?.toIso8601String(),
      'eventLocation': eventLocation,
      'eventBannerUrl': eventBannerUrl,
      'ticketTypeId': ticketTypeId,
      'ticketTypeName': ticketTypeName,
      'quantity': quantity,
      'pricePerTicket': pricePerTicket,
      'serviceFee': serviceFee,
      'totalAmount': totalAmount,
      'status': status.value,
      'ticketCodes': ticketCodes,
      'seatNumbers': seatNumbers,
      'ordererName': ordererName,
      'ordererEmail': ordererEmail,
      'ordererPhone': ordererPhone,
      'paymentMethod': paymentMethod,
      'createdAt': createdAt.toIso8601String(),
      'expiresAt': expiresAt?.toIso8601String(),
      'paidAt': paidAt?.toIso8601String(),
      'cancelledAt': cancelledAt?.toIso8601String(),
    };
  }

  BookingModel copyWith({
    String? id,
    String? userId,
    String? eventId,
    String? eventName,
    DateTime? eventDate,
    String? eventLocation,
    String? eventBannerUrl,
    String? ticketTypeId,
    String? ticketTypeName,
    int? quantity,
    double? pricePerTicket,
    double? serviceFee,
    double? totalAmount,
    BookingStatus? status,
    List<String>? ticketCodes,
    List<String>? seatNumbers,
    String? ordererName,
    String? ordererEmail,
    String? ordererPhone,
    String? paymentMethod,
    DateTime? createdAt,
    DateTime? expiresAt,
    DateTime? paidAt,
    DateTime? cancelledAt,
    bool clearSeatNumbers = false,
    bool clearExpiresAt = false,
    bool clearPaidAt = false,
    bool clearCancelledAt = false,
  }) {
    return BookingModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      eventId: eventId ?? this.eventId,
      eventName: eventName ?? this.eventName,
      eventDate: eventDate ?? this.eventDate,
      eventLocation: eventLocation ?? this.eventLocation,
      eventBannerUrl: eventBannerUrl ?? this.eventBannerUrl,
      ticketTypeId: ticketTypeId ?? this.ticketTypeId,
      ticketTypeName: ticketTypeName ?? this.ticketTypeName,
      quantity: quantity ?? this.quantity,
      pricePerTicket: pricePerTicket ?? this.pricePerTicket,
      serviceFee: serviceFee ?? this.serviceFee,
      totalAmount: totalAmount ?? this.totalAmount,
      status: status ?? this.status,
      ticketCodes: ticketCodes ?? this.ticketCodes,
      seatNumbers:
          clearSeatNumbers ? null : (seatNumbers ?? this.seatNumbers),
      ordererName: ordererName ?? this.ordererName,
      ordererEmail: ordererEmail ?? this.ordererEmail,
      ordererPhone: ordererPhone ?? this.ordererPhone,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      createdAt: createdAt ?? this.createdAt,
      expiresAt: clearExpiresAt ? null : (expiresAt ?? this.expiresAt),
      paidAt: clearPaidAt ? null : (paidAt ?? this.paidAt),
      cancelledAt:
          clearCancelledAt ? null : (cancelledAt ?? this.cancelledAt),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BookingModel &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          userId == other.userId &&
          eventId == other.eventId &&
          eventName == other.eventName &&
          eventDate == other.eventDate &&
          eventLocation == other.eventLocation &&
          eventBannerUrl == other.eventBannerUrl &&
          ticketTypeId == other.ticketTypeId &&
          ticketTypeName == other.ticketTypeName &&
          quantity == other.quantity &&
          pricePerTicket == other.pricePerTicket &&
          serviceFee == other.serviceFee &&
          totalAmount == other.totalAmount &&
          status == other.status &&
          listEquals(ticketCodes, other.ticketCodes) &&
          listEquals(seatNumbers, other.seatNumbers) &&
          ordererName == other.ordererName &&
          ordererEmail == other.ordererEmail &&
          ordererPhone == other.ordererPhone &&
          paymentMethod == other.paymentMethod &&
          createdAt == other.createdAt &&
          expiresAt == other.expiresAt &&
          paidAt == other.paidAt &&
          cancelledAt == other.cancelledAt;

  @override
  int get hashCode => Object.hashAll([
        id,
        userId,
        eventId,
        eventName,
        eventDate,
        eventLocation,
        eventBannerUrl,
        ticketTypeId,
        ticketTypeName,
        quantity,
        pricePerTicket,
        serviceFee,
        totalAmount,
        status,
        Object.hashAll(ticketCodes),
        seatNumbers == null ? null : Object.hashAll(seatNumbers!),
        ordererName,
        ordererEmail,
        ordererPhone,
        paymentMethod,
        createdAt,
        expiresAt,
        paidAt,
        cancelledAt,
      ]);

  @override
  String toString() =>
      'BookingModel(id: $id, eventName: $eventName, status: ${status.value})';
}
