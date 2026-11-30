import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/exceptions/app_exception.dart';
import '../../../shared/models/enums.dart';
import '../../../shared/models/event_model.dart';
import '../../../shared/services/local_demo_store.dart';
import '../domain/event_repository.dart';
import 'demo_event_repository.dart';

/// Implementasi [EventRepository] menggunakan Cloud Firestore (Spark Free Tier).
///
/// Sumber kebenaran stok jenis tiket berada pada array `ticketTypes` di
/// dokumen `events/{eventId}` sehingga transaksi booking selalu sinkron.
class FirestoreEventRepository implements EventRepository {
  final FirebaseFirestore _firestore;
  static const int _pageSize = 20;

  FirestoreEventRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  @override
  Future<List<EventModel>> getEvents({
    EventFilter? filter,
    DocumentSnapshot? startAfter,
  }) async {
    final page = await getEventsPage(
      filter: filter,
      startAfter: startAfter,
      pageSize: _pageSize,
    );
    return page.events;
  }

  @override
  Future<EventPageResult> getEventsPage({
    EventFilter? filter,
    DocumentSnapshot? startAfter,
    int pageSize = _pageSize,
  }) async {
    try {
      Query<Map<String, dynamic>> baseQuery = _firestore.collection('events');

      if (filter?.category != null && filter!.category!.isNotEmpty) {
        baseQuery = baseQuery.where('category', isEqualTo: filter.category);
      }
      baseQuery = baseQuery.orderBy('startDate');

      var collected = <EventModel>[];
      DocumentSnapshot? cursor = startAfter;
      bool hasMoreRaw = false;
      int rounds = 0;

      // Ambil halaman hingga cukup atau habis (maks 3 putaran agar filter tetap responsif)
      do {
        var q = baseQuery;
        if (cursor != null) {
          q = q.startAfterDocument(cursor);
        }
        q = q.limit(pageSize);

        final snapshot = await q.get();
        hasMoreRaw = snapshot.docs.length >= pageSize;
        if (snapshot.docs.isNotEmpty) {
          cursor = snapshot.docs.last;
        }

        final pageEvents = snapshot.docs
            .map((doc) => EventModel.fromFirestore(doc))
            .toList();
        collected.addAll(applyEventFilter(pageEvents, filter));
        rounds++;
      } while (hasMoreRaw && collected.length < pageSize && rounds < 3);

      return EventPageResult(
        events: collected,
        lastRawDocument: cursor,
        hasMore: hasMoreRaw,
      );
    } on FirebaseException catch (e) {
      throw ServerException(e.message ?? 'Gagal mengambil daftar acara.');
    } catch (e) {
      if (e is AppException) rethrow;
      throw const ServerException('Terjadi kesalahan saat mengambil daftar acara.');
    }
  }

  @override
  Future<EventModel> getEventById(String eventId) async {
    try {
      final doc = await _firestore.collection('events').doc(eventId).get();
      if (!doc.exists) {
        throw const ServerException('Acara tidak ditemukan.');
      }
      return EventModel.fromFirestore(doc);
    } on FirebaseException catch (e) {
      throw ServerException(e.message ?? 'Gagal mengambil detail acara.');
    } on AppException {
      rethrow;
    } catch (_) {
      throw const ServerException('Terjadi kesalahan saat mengambil detail acara.');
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
          error.message ?? 'Gagal memantau data acara.',
        );
      }
      if (error is AppException) throw error;
      throw const ServerException('Terjadi kesalahan saat memantau data acara.');
    });
  }

  @override
  Future<String> createEvent(EventModel event) async {
    try {
      final now = DateTime.now();
      final docRef = event.id.isNotEmpty && !event.id.startsWith('temp')
          ? _firestore.collection('events').doc(event.id)
          : _firestore.collection('events').doc();

      final syncedTypes = event.ticketTypes
          .asMap()
          .entries
          .map(
            (entry) => entry.value.copyWith(
              id: entry.value.id.isNotEmpty &&
                      !entry.value.id.startsWith('temp')
                  ? entry.value.id
                  : 'tt-${docRef.id}-${entry.key + 1}',
              eventId: docRef.id,
            ),
          )
          .toList();

      final eventToSave = event.copyWith(
        id: docRef.id,
        ticketTypes: syncedTypes,
        createdAt: now,
        updatedAt: now,
      );

      final batch = _firestore.batch();
      batch.set(docRef, eventToSave.toFirestore());

      if (eventToSave.hasSeatMap) {
        final seatMap =
            LocalDemoStore.generateDefaultSeatMap(docRef.id, syncedTypes);
        batch.set(
          _firestore.collection('seat_maps').doc(docRef.id),
          seatMap.toFirestore(),
        );
      }

      await batch.commit();
      return docRef.id;
    } on FirebaseException catch (e) {
      throw ServerException(e.message ?? 'Gagal membuat acara.');
    } catch (e) {
      if (e is AppException) rethrow;
      throw const ServerException('Terjadi kesalahan saat membuat acara.');
    }
  }

  @override
  Future<void> updateEvent(String eventId, EventModel event) async {
    try {
      final existingDoc =
          await _firestore.collection('events').doc(eventId).get();
      final existing =
          existingDoc.exists ? EventModel.fromFirestore(existingDoc) : null;
      final existingMap = {
        for (final t in (existing?.ticketTypes ?? [])) t.id: t,
      };

      final mergedTypes = event.ticketTypes.map((tt) {
        final prev = existingMap[tt.id];
        if (prev == null) return tt.copyWith(eventId: eventId);
        return tt.copyWith(
          eventId: eventId,
          sold: prev.sold,
          reserved: prev.reserved,
        );
      }).toList();

      final updatedEvent = event.copyWith(
        id: eventId,
        ticketTypes: mergedTypes,
        updatedAt: DateTime.now(),
      );

      final batch = _firestore.batch();
      batch.update(
        _firestore.collection('events').doc(eventId),
        updatedEvent.toFirestore(),
      );

      if (updatedEvent.hasSeatMap) {
        final seatDoc =
            await _firestore.collection('seat_maps').doc(eventId).get();
        if (!seatDoc.exists) {
          final seatMap =
              LocalDemoStore.generateDefaultSeatMap(eventId, mergedTypes);
          batch.set(
            _firestore.collection('seat_maps').doc(eventId),
            seatMap.toFirestore(),
          );
        }
      }

      await batch.commit();
    } on FirebaseException catch (e) {
      throw ServerException(e.message ?? 'Gagal memperbarui acara.');
    } catch (e) {
      if (e is AppException) rethrow;
      throw const ServerException('Terjadi kesalahan saat memperbarui acara.');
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
      throw const ServerException('Terjadi kesalahan saat membatalkan acara.');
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
        e.message ?? 'Gagal mengambil daftar acara penyelenggara.',
      );
    } catch (e) {
      if (e is AppException) rethrow;
      throw const ServerException(
        'Terjadi kesalahan saat mengambil daftar acara penyelenggara.',
      );
    }
  }
}
