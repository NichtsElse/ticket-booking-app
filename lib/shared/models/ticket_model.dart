import 'package:cloud_firestore/cloud_firestore.dart';

import 'enums.dart';
import 'firestore_parse_utils.dart';

/// Model data untuk tiket yang sudah diterbitkan.
/// Koleksi Firestore: `tickets/{ticketCode}`
class TicketModel {
  final String code;
  final String bookingId;
  final String userId;
  final String eventId;
  final String eventName;
  final DateTime eventDate;
  final String eventLocation;
  final String ticketTypeName;
  final String? seatNumber;
  final TicketStatus status;
  final DateTime issuedAt;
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

  factory TicketModel.fromFirestore(DocumentSnapshot doc) {
    final data = (doc.data() as Map<String, dynamic>?) ?? <String, dynamic>{};
    return TicketModel.fromMap(data, code: doc.id);
  }

  factory TicketModel.fromMap(Map<String, dynamic> data, {String? code}) {
    return TicketModel(
      code: code ?? (data['code'] as String? ?? ''),
      bookingId: (data['bookingId'] as String?) ?? '',
      userId: (data['userId'] as String?) ?? '',
      eventId: (data['eventId'] as String?) ?? '',
      eventName: (data['eventName'] as String?) ?? '',
      eventDate: parseDateTime(data['eventDate']),
      eventLocation: (data['eventLocation'] as String?) ?? '',
      ticketTypeName: (data['ticketTypeName'] as String?) ?? '',
      seatNumber: data['seatNumber'] as String?,
      status: TicketStatusExtension.fromString(
        (data['status'] as String?) ?? 'aktif',
      ),
      issuedAt: parseDateTime(data['issuedAt']),
      usedAt: parseNullableDateTime(data['usedAt']),
    );
  }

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

  Map<String, dynamic> toMap() {
    return {
      'code': code,
      'bookingId': bookingId,
      'userId': userId,
      'eventId': eventId,
      'eventName': eventName,
      'eventDate': eventDate.toIso8601String(),
      'eventLocation': eventLocation,
      'ticketTypeName': ticketTypeName,
      'seatNumber': seatNumber,
      'status': status.value,
      'issuedAt': issuedAt.toIso8601String(),
      'usedAt': usedAt?.toIso8601String(),
    };
  }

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
      seatNumber: clearSeatNumber ? null : (seatNumber ?? this.seatNumber),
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
          code == other.code &&
          bookingId == other.bookingId &&
          userId == other.userId &&
          eventId == other.eventId &&
          eventName == other.eventName &&
          eventDate == other.eventDate &&
          eventLocation == other.eventLocation &&
          ticketTypeName == other.ticketTypeName &&
          seatNumber == other.seatNumber &&
          status == other.status &&
          issuedAt == other.issuedAt &&
          usedAt == other.usedAt;

  @override
  int get hashCode => Object.hash(
        code,
        bookingId,
        userId,
        eventId,
        eventName,
        eventDate,
        eventLocation,
        ticketTypeName,
        seatNumber,
        status,
        issuedAt,
        usedAt,
      );

  @override
  String toString() =>
      'TicketModel(code: $code, eventName: $eventName, status: ${status.value})';
}
