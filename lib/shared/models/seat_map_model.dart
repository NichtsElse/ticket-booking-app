import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import 'enums.dart';

/// Model data untuk kursi individual dalam peta kursi.
class SeatModel {
  final String seatNumber;
  final String ticketTypeId;
  final SeatStatus status;

  const SeatModel({
    required this.seatNumber,
    required this.ticketTypeId,
    required this.status,
  });

  factory SeatModel.fromMap(Map<String, dynamic> data) {
    return SeatModel(
      seatNumber: (data['seatNumber'] as String?) ?? '',
      ticketTypeId: (data['ticketTypeId'] as String?) ?? '',
      status: SeatStatusExtension.fromString(
        (data['status'] as String?) ?? 'tersedia',
      ),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'seatNumber': seatNumber,
      'ticketTypeId': ticketTypeId,
      'status': status.value,
    };
  }

  SeatModel copyWith({
    String? seatNumber,
    String? ticketTypeId,
    SeatStatus? status,
  }) {
    return SeatModel(
      seatNumber: seatNumber ?? this.seatNumber,
      ticketTypeId: ticketTypeId ?? this.ticketTypeId,
      status: status ?? this.status,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SeatModel &&
          runtimeType == other.runtimeType &&
          seatNumber == other.seatNumber &&
          ticketTypeId == other.ticketTypeId &&
          status == other.status;

  @override
  int get hashCode => Object.hash(seatNumber, ticketTypeId, status);

  @override
  String toString() =>
      'SeatModel(seatNumber: $seatNumber, status: ${status.value})';
}

/// Model data untuk peta kursi suatu acara.
/// Koleksi Firestore: `seat_maps/{eventId}`
class SeatMapModel {
  final String eventId;
  final int rows;
  final int columns;
  final List<SeatModel> seats;

  const SeatMapModel({
    required this.eventId,
    required this.rows,
    required this.columns,
    required this.seats,
  });

  int get availableCount =>
      seats.where((s) => s.status == SeatStatus.tersedia).length;

  int get occupiedCount =>
      seats.where((s) => s.status == SeatStatus.terisi).length;

  int get selectedCount =>
      seats.where((s) => s.status == SeatStatus.dipilih).length;

  SeatModel? findSeat(String seatNumber) {
    for (final s in seats) {
      if (s.seatNumber == seatNumber) return s;
    }
    return null;
  }

  factory SeatMapModel.fromFirestore(DocumentSnapshot doc) {
    final data = (doc.data() as Map<String, dynamic>?) ?? <String, dynamic>{};
    return SeatMapModel.fromMap(data, eventId: doc.id);
  }

  factory SeatMapModel.fromMap(Map<String, dynamic> data, {String? eventId}) {
    final seatsData = (data['seats'] as List<dynamic>?) ?? [];
    return SeatMapModel(
      eventId: eventId ?? (data['eventId'] as String? ?? ''),
      rows: (data['rows'] as num?)?.toInt() ?? 0,
      columns: (data['columns'] as num?)?.toInt() ?? 0,
      seats: seatsData
          .map((e) => SeatModel.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'rows': rows,
      'columns': columns,
      'seats': seats.map((s) => s.toMap()).toList(),
    };
  }

  Map<String, dynamic> toMap() {
    return {
      'eventId': eventId,
      'rows': rows,
      'columns': columns,
      'seats': seats.map((s) => s.toMap()).toList(),
    };
  }

  SeatMapModel copyWith({
    String? eventId,
    int? rows,
    int? columns,
    List<SeatModel>? seats,
  }) {
    return SeatMapModel(
      eventId: eventId ?? this.eventId,
      rows: rows ?? this.rows,
      columns: columns ?? this.columns,
      seats: seats ?? this.seats,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SeatMapModel &&
          runtimeType == other.runtimeType &&
          eventId == other.eventId &&
          rows == other.rows &&
          columns == other.columns &&
          listEquals(seats, other.seats);

  @override
  int get hashCode =>
      Object.hash(eventId, rows, columns, Object.hashAll(seats));

  @override
  String toString() =>
      'SeatMapModel(eventId: $eventId, rows: $rows, columns: $columns, seats: ${seats.length})';
}
