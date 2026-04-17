import 'package:cloud_firestore/cloud_firestore.dart';
import 'enums.dart';

/// Model data untuk tiket yang sudah diterbitkan.
/// Koleksi Firestore: `tickets/{ticketCode}`
class TicketModel {
  /// UUID v4 — sama dengan Kode_Tiket
  final String code;

  final String bookingId;
  final String userId;
  final String eventId;
  final String eventName;
  final DateTime eventDate;
  final String eventLocation;
  final String ticketTypeName;

  /// Nomor kursi; null jika acara tidak memiliki peta kursi
  final String? seatNumber;

  final TicketStatus status;
  final DateTime issuedAt;

  /// Waktu tiket digunakan; null jika belum digunakan
  final DateTime? usedAt;

  const TicketModel({
    required this.code,
    required this.bookingId,
    required this.userId,
    required this.eventId,
    required this.eventName,
    required this.eventDate,
    required this.eventLocation,
    required this.ticketTypeName,
    this.seatNumber,
    required this.status,
    required this.issuedAt,
    this.usedAt,
  });

  /// Membuat [TicketModel] dari dokumen Firestore.
  factory TicketModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return TicketModel(
      code: doc.id,
      bookingId: data['bookingId'] as String,
      userId: data['userId'] as String,
      eventId: data['eventId'] as String,
      eventName: data['eventName'] as String,
      eventDate: (data['eventDate'] as Timestamp).toDate(),
      eventLocation: data['eventLocation'] as String,
      ticketTypeName: data['ticketTypeName'] as String,
      seatNumber: data['seatNumber'] as String?,
      status: TicketStatusExtension.fromString(
          data['status'] as String? ?? 'aktif'),
      issuedAt: (data['issuedAt'] as Timestamp).toDate(),
      usedAt: data['usedAt'] != null
          ? (data['usedAt'] as Timestamp).toDate()
          : null,
    );
  }

  /// Mengonversi model ke Map untuk disimpan ke Firestore.
  Map<String, dynamic> toFirestore() {
    return {
      'bookingId': bookingId,
      'userId': userId,
      'eventId': eventId,
      'eventName': eventName,
      'eventDate': Timestamp.fromDate(eventDate),
      'eventLocation': eventLocation,
      'ticketTypeName': ticketTypeName,
      'seatNumber': seatNumber,
      'status': status.value,
      'issuedAt': Timestamp.fromDate(issuedAt),
      'usedAt': usedAt != null ? Timestamp.fromDate(usedAt!) : null,
    };
  }

  /// Membuat salinan model dengan nilai yang diperbarui.
  TicketModel copyWith({
    String? code,
    String? bookingId,
    String? userId,
    String? eventId,
    String? eventName,
    DateTime? eventDate,
    String? eventLocation,
    String? ticketTypeName,
    String? seatNumber,
    TicketStatus? status,
    DateTime? issuedAt,
    DateTime? usedAt,
    bool clearSeatNumber = false,
    bool clearUsedAt = false,
  }) {
    return TicketModel(
      code: code ?? this.code,
      bookingId: bookingId ?? this.bookingId,
      userId: userId ?? this.userId,
      eventId: eventId ?? this.eventId,
      eventName: eventName ?? this.eventName,
      eventDate: eventDate ?? this.eventDate,
      eventLocation: eventLocation ?? this.eventLocation,
      ticketTypeName: ticketTypeName ?? this.ticketTypeName,
      seatNumber:
          clearSeatNumber ? null : (seatNumber ?? this.seatNumber),
      status: status ?? this.status,
      issuedAt: issuedAt ?? this.issuedAt,
      usedAt: clearUsedAt ? null : (usedAt ?? this.usedAt),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TicketModel &&
          runtimeType == other.runtimeType &&
          code == other.code;

  @override
  int get hashCode => code.hashCode;

  @override
  String toString() =>
      'TicketModel(code: $code, eventName: $eventName, status: ${status.value})';
}
