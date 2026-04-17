import 'dart:convert';

import 'package:hive_flutter/hive_flutter.dart';

import '../models/booking_model.dart';
import '../models/enums.dart';

/// Layanan penyimpanan tiket aktif secara lokal menggunakan Hive.
/// Menyimpan data pemesanan dengan status [BookingStatus.berhasil] agar
/// QR Code tetap dapat diakses saat perangkat offline.
///
/// Requirements: 7.3, 12.2
class TicketCacheService {
  static const String _boxName = 'active_tickets';

  /// Membuka Hive box. Dipanggil sekali saat inisialisasi aplikasi.
  static Future<void> openBox() async {
    if (!Hive.isBoxOpen(_boxName)) {
      await Hive.openBox<String>(_boxName);
    }
  }

  Box<String> get _box => Hive.box<String>(_boxName);

  /// Menyimpan tiket ke cache lokal.
  /// Hanya tiket dengan status [BookingStatus.berhasil] yang disimpan.
  Future<void> saveTicket(BookingModel booking) async {
    if (booking.status != BookingStatus.berhasil) return;
    final json = jsonEncode(_bookingToJson(booking));
    await _box.put(booking.id, json);
  }

  /// Mengambil tiket dari cache berdasarkan [bookingId].
  /// Mengembalikan null jika tidak ditemukan.
  BookingModel? getTicket(String bookingId) {
    final json = _box.get(bookingId);
    if (json == null) return null;
    try {
      final map = jsonDecode(json) as Map<String, dynamic>;
      return _bookingFromJson(map);
    } catch (_) {
      return null;
    }
  }

  /// Mengambil semua tiket yang tersimpan di cache.
  List<BookingModel> getAllTickets() {
    final result = <BookingModel>[];
    for (final key in _box.keys) {
      final json = _box.get(key as String);
      if (json == null) continue;
      try {
        final map = jsonDecode(json) as Map<String, dynamic>;
        result.add(_bookingFromJson(map));
      } catch (_) {
        // Lewati entri yang rusak
      }
    }
    return result;
  }

  /// Menghapus tiket dari cache berdasarkan [bookingId].
  Future<void> deleteTicket(String bookingId) async {
    await _box.delete(bookingId);
  }

  /// Menghapus semua tiket dari cache.
  Future<void> clearAll() async {
    await _box.clear();
  }

  // ── Serialisasi manual (tanpa TypeAdapter) ──────────────────────────────

  Map<String, dynamic> _bookingToJson(BookingModel b) {
    return {
      'id': b.id,
      'userId': b.userId,
      'eventId': b.eventId,
      'eventName': b.eventName,
      'ticketTypeId': b.ticketTypeId,
      'ticketTypeName': b.ticketTypeName,
      'quantity': b.quantity,
      'pricePerTicket': b.pricePerTicket,
      'serviceFee': b.serviceFee,
      'totalAmount': b.totalAmount,
      'status': b.status.value,
      'ticketCodes': b.ticketCodes,
      'seatNumbers': b.seatNumbers,
      'ordererName': b.ordererName,
      'ordererEmail': b.ordererEmail,
      'ordererPhone': b.ordererPhone,
      'createdAt': b.createdAt.toIso8601String(),
      'expiresAt': b.expiresAt?.toIso8601String(),
      'paidAt': b.paidAt?.toIso8601String(),
      'cancelledAt': b.cancelledAt?.toIso8601String(),
    };
  }

  BookingModel _bookingFromJson(Map<String, dynamic> m) {
    return BookingModel(
      id: m['id'] as String,
      userId: m['userId'] as String,
      eventId: m['eventId'] as String,
      eventName: m['eventName'] as String,
      ticketTypeId: m['ticketTypeId'] as String,
      ticketTypeName: m['ticketTypeName'] as String,
      quantity: m['quantity'] as int,
      pricePerTicket: (m['pricePerTicket'] as num).toDouble(),
      serviceFee: (m['serviceFee'] as num).toDouble(),
      totalAmount: (m['totalAmount'] as num).toDouble(),
      status: BookingStatusExtension.fromString(m['status'] as String),
      ticketCodes: List<String>.from(
          (m['ticketCodes'] as List<dynamic>?) ?? []),
      seatNumbers: m['seatNumbers'] != null
          ? List<String>.from(m['seatNumbers'] as List<dynamic>)
          : null,
      ordererName: m['ordererName'] as String,
      ordererEmail: m['ordererEmail'] as String,
      ordererPhone: m['ordererPhone'] as String,
      createdAt: DateTime.parse(m['createdAt'] as String),
      expiresAt: m['expiresAt'] != null
          ? DateTime.parse(m['expiresAt'] as String)
          : null,
      paidAt: m['paidAt'] != null
          ? DateTime.parse(m['paidAt'] as String)
          : null,
      cancelledAt: m['cancelledAt'] != null
          ? DateTime.parse(m['cancelledAt'] as String)
          : null,
    );
  }
}
