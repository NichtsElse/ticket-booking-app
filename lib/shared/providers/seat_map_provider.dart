import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/seat_map_model.dart';

/// Provider untuk memuat peta kursi dari Firestore.
///
/// Mengambil dokumen dari koleksi `seat_maps/{eventId}`.
///
/// Requirements: 4.8, 4.9
final seatMapProvider =
    FutureProvider.family<SeatMapModel, String>((ref, eventId) async {
  final doc = await FirebaseFirestore.instance
      .collection('seat_maps')
      .doc(eventId)
      .get();

  if (!doc.exists) {
    throw Exception('Peta kursi tidak ditemukan untuk acara ini.');
  }

  return SeatMapModel.fromFirestore(doc);
});
