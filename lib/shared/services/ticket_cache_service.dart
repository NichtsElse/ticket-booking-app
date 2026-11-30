import 'dart:convert';

import 'package:hive_flutter/hive_flutter.dart';

import '../models/booking_model.dart';
import '../models/enums.dart';

/// Layanan penyimpanan tiket aktif secara lokal menggunakan Hive.
/// Menyimpan data pemesanan dengan status [BookingStatus.berhasil] agar
/// QR Code tetap dapat diakses saat perangkat offline.
class TicketCacheService {
  static const String _boxName = 'active_tickets';

  static Future<void> openBox() async {
    if (!Hive.isBoxOpen(_boxName)) {
      await Hive.openBox<String>(_boxName);
    }
  }

  Box<String>? get _boxOrNull =>
      Hive.isBoxOpen(_boxName) ? Hive.box<String>(_boxName) : null;

  Future<void> saveTicket(BookingModel booking) async {
    if (booking.status != BookingStatus.berhasil) return;
    final box = _boxOrNull;
    if (box == null) return;
    await box.put(booking.id, jsonEncode(booking.toMap()));
  }

  BookingModel? getTicket(String bookingId) {
    final box = _boxOrNull;
    if (box == null) return null;
    final json = box.get(bookingId);
    if (json == null) return null;
    try {
      final map = jsonDecode(json) as Map<String, dynamic>;
      return BookingModel.fromMap(map);
    } catch (_) {
      return null;
    }
  }

  List<BookingModel> getAllTickets({String? userId}) {
    final box = _boxOrNull;
    if (box == null) return const [];
    final result = <BookingModel>[];
    for (final key in box.keys) {
      final json = box.get(key);
      if (json == null) continue;
      try {
        final map = jsonDecode(json) as Map<String, dynamic>;
        final model = BookingModel.fromMap(map);
        if (userId == null || model.userId == userId) {
          result.add(model);
        }
      } catch (_) {
        // Lewati entri yang rusak
      }
    }
    result.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return result;
  }

  Future<void> deleteTicket(String bookingId) async {
    final box = _boxOrNull;
    if (box == null) return;
    await box.delete(bookingId);
  }

  Future<void> clearAll() async {
    final box = _boxOrNull;
    if (box == null) return;
    await box.clear();
  }
}
