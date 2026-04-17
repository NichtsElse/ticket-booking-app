import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/exceptions/app_exception.dart';
import '../../../shared/models/enums.dart';
import '../../../shared/models/event_model.dart';
import '../domain/event_repository.dart';

/// Implementasi [EventRepository] menggunakan Cloud Firestore.
///
/// Koleksi Firestore: `events/{eventId}`
class FirestoreEventRepository implements EventRepository {
  final FirebaseFirestore _firestore;

  /// Jumlah acara per halaman untuk pagination
  static const int _pageSize = 20;

  FirestoreEventRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  @override
  Future<List<EventModel>> getEvents({
    EventFilter? filter,
    DocumentSnapshot? startAfter,
  }) async {
    try {
      // Ambil semua event, sort by startDate
      Query<Map<String, dynamic>> query = _firestore
          .collection('events')
          .orderBy('startDate');

      if (startAfter != null) {
        query = query.startAfterDocument(startAfter);
      }

      query = query.limit(_pageSize);

      final snapshot = await query.get();
      List<EventModel> events = snapshot.docs
          .map((doc) => EventModel.fromFirestore(doc))
          .toList();

      if (filter == null) return events;

      // Filter di client untuk menghindari composite index Firestore

      // Filter kategori
      if (filter.category != null && filter.category!.isNotEmpty) {
        events = events.where((e) => e.category == filter.category).toList();
      }

      // Filter kota
      if (filter.city != null && filter.city!.isNotEmpty) {
        events = events.where((e) =>
            e.city.toLowerCase() == filter.city!.toLowerCase()).toList();
      }

      // Filter rentang tanggal
      if (filter.startDateFrom != null) {
        events = events.where((e) =>
            e.startDate.isAfter(filter.startDateFrom!) ||
            e.startDate.isAtSameMomentAs(filter.startDateFrom!)).toList();
      }
      if (filter.startDateTo != null) {
        events = events.where((e) =>
            e.startDate.isBefore(filter.startDateTo!) ||
            e.startDate.isAtSameMomentAs(filter.startDateTo!)).toList();
      }

      // Filter pencarian teks
      if (filter.searchQuery != null && filter.searchQuery!.isNotEmpty) {
        final q = filter.searchQuery!.toLowerCase();
        events = events.where((e) =>
            e.name.toLowerCase().contains(q) ||
            e.organizerName.toLowerCase().contains(q) ||
            e.location.toLowerCase().contains(q)).toList();
      }

      // Filter rentang harga
      if (filter.minPrice != null || filter.maxPrice != null) {
        events = events.where((e) {
          final lowestPrice = e.lowestPrice;
          if (lowestPrice == null) return false;
          if (filter.minPrice != null && lowestPrice < filter.minPrice!) return false;
          if (filter.maxPrice != null && lowestPrice > filter.maxPrice!) return false;
          return true;
        }).toList();
      }

      return events;
    } on FirebaseException catch (e) {
      throw ServerException(e.message ?? 'Gagal mengambil daftar acara.');
    } catch (e) {
      if (e is AppException) rethrow;
      throw ServerException('Terjadi kesalahan saat mengambil daftar acara.');
    }
  }

  @override
  Future<EventModel> getEventById(String eventId) async {
    try {
      final doc =
          await _firestore.collection('events').doc(eventId).get();

      if (!doc.exists) {
        throw const ServerException('Acara tidak ditemukan.');
      }

      return EventModel.fromFirestore(doc);
    } on FirebaseException catch (e) {
      throw ServerException(e.message ?? 'Gagal mengambil detail acara.');
    } on AppException {
      rethrow;
    } catch (e) {
      throw ServerException('Terjadi kesalahan saat mengambil detail acara.');
    }
  }

  @override
  Stream<EventModel> watchEvent(String eventId) {
    return _firestore
        .collection('events')
        .doc(eventId)
        .snapshots()
        .map((doc) {
      if (!doc.exists) {
        throw const ServerException('Acara tidak ditemukan.');
      }
      return EventModel.fromFirestore(doc);
    }).handleError((Object error) {
      if (error is FirebaseException) {
        throw ServerException(
            error.message ?? 'Gagal memantau data acara.');
      }
      if (error is AppException) throw error;
      throw ServerException('Terjadi kesalahan saat memantau data acara.');
    });
  }

  @override
  Future<String> createEvent(EventModel event) async {
    try {
      final now = DateTime.now();
      final eventData = event.toFirestore();
      eventData['createdAt'] = Timestamp.fromDate(now);
      eventData['updatedAt'] = Timestamp.fromDate(now);

      final docRef =
          await _firestore.collection('events').add(eventData);
      return docRef.id;
    } on FirebaseException catch (e) {
      throw ServerException(e.message ?? 'Gagal membuat acara.');
    } catch (e) {
      if (e is AppException) rethrow;
      throw ServerException('Terjadi kesalahan saat membuat acara.');
    }
  }

  @override
  Future<void> updateEvent(String eventId, EventModel event) async {
    try {
      final eventData = event.toFirestore();
      eventData['updatedAt'] = Timestamp.fromDate(DateTime.now());

      await _firestore
          .collection('events')
          .doc(eventId)
          .update(eventData);
    } on FirebaseException catch (e) {
      throw ServerException(e.message ?? 'Gagal memperbarui acara.');
    } catch (e) {
      if (e is AppException) rethrow;
      throw ServerException('Terjadi kesalahan saat memperbarui acara.');
    }
  }

  @override
  Future<void> cancelEvent(String eventId) async {
    try {
      await _firestore.collection('events').doc(eventId).update({
        'status': EventStatus.dibatalkan.value,
        'updatedAt': Timestamp.fromDate(DateTime.now()),
      });
    } on FirebaseException catch (e) {
      throw ServerException(e.message ?? 'Gagal membatalkan acara.');
    } catch (e) {
      if (e is AppException) rethrow;
      throw ServerException('Terjadi kesalahan saat membatalkan acara.');
    }
  }

  @override
  Future<List<EventModel>> getOrganizerEvents(String organizerId) async {
    try {
      final snapshot = await _firestore
          .collection('events')
          .where('organizerId', isEqualTo: organizerId)
          .orderBy('startDate', descending: true)
          .get();

      return snapshot.docs
          .map((doc) => EventModel.fromFirestore(doc))
          .toList();
    } on FirebaseException catch (e) {
      throw ServerException(
          e.message ?? 'Gagal mengambil daftar acara penyelenggara.');
    } catch (e) {
      if (e is AppException) rethrow;
      throw ServerException(
          'Terjadi kesalahan saat mengambil daftar acara penyelenggara.');
    }
  }

  /// Mengambil [DocumentSnapshot] mentah dari Firestore berdasarkan ID acara.
  ///
  /// Digunakan oleh [PaginatedEventsNotifier] sebagai cursor untuk
  /// `startAfterDocument` pada pagination halaman berikutnya.
  Future<DocumentSnapshot<Map<String, dynamic>>> getDocumentSnapshot(
    String eventId,
  ) async {
    try {
      return await _firestore.collection('events').doc(eventId).get();
    } on FirebaseException catch (e) {
      throw ServerException(
          e.message ?? 'Gagal mengambil snapshot dokumen acara.');
    } catch (e) {
      if (e is AppException) rethrow;
      throw ServerException(
          'Terjadi kesalahan saat mengambil snapshot dokumen acara.');
    }
  }
}
