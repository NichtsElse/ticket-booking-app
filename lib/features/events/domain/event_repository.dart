import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../shared/models/event_model.dart';

/// Filter untuk pencarian dan penyaringan acara.
class EventFilter {
  /// Kategori acara: musik | olahraga | teater | seminar | pameran
  final String? category;

  /// Batas awal rentang tanggal acara
  final DateTime? startDateFrom;

  /// Batas akhir rentang tanggal acara
  final DateTime? startDateTo;

  /// Harga tiket minimum
  final double? minPrice;

  /// Harga tiket maksimum
  final double? maxPrice;

  /// Kota penyelenggaraan acara
  final String? city;

  /// Kata kunci pencarian (nama acara, penyelenggara, atau lokasi)
  final String? searchQuery;

  const EventFilter({
    this.category,
    this.startDateFrom,
    this.startDateTo,
    this.minPrice,
    this.maxPrice,
    this.city,
    this.searchQuery,
  });

  /// Apakah filter ini kosong (tidak ada kriteria yang diterapkan)
  bool get isEmpty =>
      category == null &&
      startDateFrom == null &&
      startDateTo == null &&
      minPrice == null &&
      maxPrice == null &&
      city == null &&
      (searchQuery == null || searchQuery!.isEmpty);

  EventFilter copyWith({
    String? category,
    DateTime? startDateFrom,
    DateTime? startDateTo,
    double? minPrice,
    double? maxPrice,
    String? city,
    String? searchQuery,
    bool clearCategory = false,
    bool clearCity = false,
    bool clearSearchQuery = false,
  }) {
    return EventFilter(
      category: clearCategory ? null : (category ?? this.category),
      startDateFrom: startDateFrom ?? this.startDateFrom,
      startDateTo: startDateTo ?? this.startDateTo,
      minPrice: minPrice ?? this.minPrice,
      maxPrice: maxPrice ?? this.maxPrice,
      city: clearCity ? null : (city ?? this.city),
      searchQuery:
          clearSearchQuery ? null : (searchQuery ?? this.searchQuery),
    );
  }

  @override
  String toString() =>
      'EventFilter(category: $category, city: $city, query: $searchQuery)';
}

/// Interface abstrak untuk operasi data acara.
///
/// Implementasi konkret: [FirestoreEventRepository]
abstract class EventRepository {
  /// Mengambil daftar acara dengan filter dan pagination opsional.
  ///
  /// [filter] — kriteria penyaringan acara.
  /// [startAfter] — dokumen terakhir dari halaman sebelumnya (untuk pagination).
  Future<List<EventModel>> getEvents({
    EventFilter? filter,
    DocumentSnapshot? startAfter,
  });

  /// Mengambil detail acara berdasarkan ID.
  ///
  /// Throws [ServerException] jika acara tidak ditemukan.
  Future<EventModel> getEventById(String eventId);

  /// Stream real-time untuk memantau perubahan data acara.
  Stream<EventModel> watchEvent(String eventId);

  /// Membuat acara baru di Firestore.
  ///
  /// Mengembalikan ID dokumen acara yang baru dibuat.
  /// Throws [UnauthorizedException] jika pengguna bukan penyelenggara.
  Future<String> createEvent(EventModel event);

  /// Memperbarui data acara yang sudah ada.
  ///
  /// Throws [UnauthorizedException] jika pengguna bukan pemilik acara.
  Future<void> updateEvent(String eventId, EventModel event);

  /// Membatalkan acara dan memperbarui status menjadi `dibatalkan`.
  ///
  /// Throws [UnauthorizedException] jika pengguna bukan pemilik acara.
  Future<void> cancelEvent(String eventId);

  /// Mengambil semua acara milik penyelenggara berdasarkan [organizerId].
  ///
  /// Diurutkan berdasarkan tanggal mulai secara descending (terbaru di atas).
  ///
  /// Requirements: 9.1, 9.7
  Future<List<EventModel>> getOrganizerEvents(String organizerId);
}
