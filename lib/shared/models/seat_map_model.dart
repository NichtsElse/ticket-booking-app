import 'package:cloud_firestore/cloud_firestore.dart';
import 'enums.dart';

/// Model data untuk kursi individual dalam peta kursi.
class SeatModel {
  /// Format: A1, A2, B1, dll
  final String seatNumber;

  /// ID jenis tiket yang berlaku untuk kursi ini
  final String ticketTypeId;

  final SeatStatus status;

  const SeatModel({
    required this.seatNumber,
    required this.ticketTypeId,
    required this.status,
  });

  /// Membuat [SeatModel] dari Map.
  factory SeatModel.fromMap(Map<String, dynamic> data) {
    return SeatModel(
      seatNumber: data['seatNumber'] as String,
      ticketTypeId: data['ticketTypeId'] as String,
      status: SeatStatusExtension.fromString(
          data['status'] as String? ?? 'tersedia'),
    );
  }

  /// Mengonversi model ke Map.
  Map<String, dynamic> toMap() {
    return {
      'seatNumber': seatNumber,
      'ticketTypeId': ticketTypeId,
      'status': status.value,
    };
  }

  /// Membuat salinan model dengan nilai yang diperbarui.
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
          seatNumber == other.seatNumber;

  @override
  int get hashCode => seatNumber.hashCode;

  @override
  String toString() =>
      'SeatModel(seatNumber: $seatNumber, status: ${status.value})';
}

/// Model data untuk peta kursi suatu acara.
/// Koleksi Firestore: `seat_maps/{eventId}`
class SeatMapModel {
  final String eventId;

  /// Jumlah baris kursi
  final int rows;

  /// Jumlah kolom kursi
  final int columns;

  /// Daftar semua kursi dalam peta
  final List<SeatModel> seats;

  const SeatMapModel({
    required this.eventId,
    required this.rows,
    required this.columns,
    required this.seats,
  });

  /// Jumlah kursi yang tersedia
  int get availableCount =>
      seats.where((s) => s.status == SeatStatus.tersedia).length;

  /// Jumlah kursi yang sudah terisi
  int get occupiedCount =>
      seats.where((s) => s.status == SeatStatus.terisi).length;

  /// Jumlah kursi yang sedang dipilih (sementara)
  int get selectedCount =>
      seats.where((s) => s.status == SeatStatus.dipilih).length;

  /// Mencari kursi berdasarkan nomor kursi
  SeatModel? findSeat(String seatNumber) {
    try {
      return seats.firstWhere((s) => s.seatNumber == seatNumber);
    } catch (_) {
      return null;
    }
  }

  /// Membuat [SeatMapModel] dari dokumen Firestore.
  factory SeatMapModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final seatsData = (data['seats'] as List<dynamic>?) ?? [];

    return SeatMapModel(
      eventId: doc.id,
      rows: data['rows'] as int,
      columns: data['columns'] as int,
      seats: seatsData
          .map((e) => SeatModel.fromMap(e as Map<String, dynamic>))
          .toList(),
    );
  }

  /// Mengonversi model ke Map untuk disimpan ke Firestore.
  Map<String, dynamic> toFirestore() {
    return {
      'rows': rows,
      'columns': columns,
      'seats': seats.map((s) => s.toMap()).toList(),
    };
  }

  /// Membuat salinan model dengan nilai yang diperbarui.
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
          eventId == other.eventId;

  @override
  int get hashCode => eventId.hashCode;

  @override
  String toString() =>
      'SeatMapModel(eventId: $eventId, rows: $rows, columns: $columns, seats: ${seats.length})';
}
