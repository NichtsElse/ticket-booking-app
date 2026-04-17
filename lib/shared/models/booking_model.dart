import 'package:cloud_firestore/cloud_firestore.dart';
import 'enums.dart';

/// Model data untuk pemesanan tiket.
/// Koleksi Firestore: `bookings/{bookingId}`
class BookingModel {
  final String id;
  final String userId;
  final String eventId;
  final String eventName;
  final String ticketTypeId;
  final String ticketTypeName;

  /// Jumlah tiket yang dipesan (1–5)
  final int quantity;

  final double pricePerTicket;
  final double serviceFee;
  final double totalAmount;

  final BookingStatus status;

  /// Kode tiket UUID v4; diisi setelah pembayaran berhasil
  final List<String> ticketCodes;

  /// Nomor kursi; null jika acara tidak memiliki peta kursi
  final List<String>? seatNumbers;

  final String ordererName;
  final String ordererEmail;
  final String ordererPhone;

  final DateTime createdAt;

  /// Batas waktu pembayaran: createdAt + 15 menit
  final DateTime? expiresAt;

  final DateTime? paidAt;
  final DateTime? cancelledAt;

  const BookingModel({
    required this.id,
    required this.userId,
    required this.eventId,
    required this.eventName,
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
    required this.createdAt,
    this.expiresAt,
    this.paidAt,
    this.cancelledAt,
  });

  /// Apakah pemesanan sudah kadaluarsa
  bool get isExpired =>
      expiresAt != null && DateTime.now().isAfter(expiresAt!);

  /// Membuat [BookingModel] dari dokumen Firestore.
  factory BookingModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return BookingModel(
      id: doc.id,
      userId: data['userId'] as String,
      eventId: data['eventId'] as String,
      eventName: data['eventName'] as String,
      ticketTypeId: data['ticketTypeId'] as String,
      ticketTypeName: data['ticketTypeName'] as String,
      quantity: data['quantity'] as int,
      pricePerTicket: (data['pricePerTicket'] as num).toDouble(),
      serviceFee: (data['serviceFee'] as num).toDouble(),
      totalAmount: (data['totalAmount'] as num).toDouble(),
      status: BookingStatusExtension.fromString(
          data['status'] as String? ?? 'menunggu_pembayaran'),
      ticketCodes: List<String>.from(
          (data['ticketCodes'] as List<dynamic>?) ?? []),
      seatNumbers: data['seatNumbers'] != null
          ? List<String>.from(data['seatNumbers'] as List<dynamic>)
          : null,
      ordererName: data['ordererName'] as String,
      ordererEmail: data['ordererEmail'] as String,
      ordererPhone: data['ordererPhone'] as String,
      createdAt: (data['createdAt'] as Timestamp).toDate(),
      expiresAt: data['expiresAt'] != null
          ? (data['expiresAt'] as Timestamp).toDate()
          : null,
      paidAt: data['paidAt'] != null
          ? (data['paidAt'] as Timestamp).toDate()
          : null,
      cancelledAt: data['cancelledAt'] != null
          ? (data['cancelledAt'] as Timestamp).toDate()
          : null,
    );
  }

  /// Mengonversi model ke Map untuk disimpan ke Firestore.
  Map<String, dynamic> toFirestore() {
    return {
      'userId': userId,
      'eventId': eventId,
      'eventName': eventName,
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
      'createdAt': Timestamp.fromDate(createdAt),
      'expiresAt':
          expiresAt != null ? Timestamp.fromDate(expiresAt!) : null,
      'paidAt': paidAt != null ? Timestamp.fromDate(paidAt!) : null,
      'cancelledAt':
          cancelledAt != null ? Timestamp.fromDate(cancelledAt!) : null,
    };
  }

  /// Membuat salinan model dengan nilai yang diperbarui.
  BookingModel copyWith({
    String? id,
    String? userId,
    String? eventId,
    String? eventName,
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
      createdAt: createdAt ?? this.createdAt,
      expiresAt:
          clearExpiresAt ? null : (expiresAt ?? this.expiresAt),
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
          id == other.id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() =>
      'BookingModel(id: $id, eventName: $eventName, status: ${status.value})';
}
