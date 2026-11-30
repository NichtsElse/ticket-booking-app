import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/exceptions/app_exception.dart';
import '../../../shared/models/enums.dart';
import '../../../shared/models/event_model.dart';
import '../../../shared/models/notification_model.dart';
import '../../../shared/services/local_demo_store.dart';
import '../domain/event_repository.dart';

/// Helper filter sisi klien bersama untuk [DemoEventRepository] & [FirestoreEventRepository].
List<EventModel> applyEventFilter(
  List<EventModel> source,
  EventFilter? filter, {
  bool excludeCancelled = true,
}) {
  var events = source;
  if (excludeCancelled) {
    events = events
        .where((e) => e.status != EventStatus.dibatalkan)
        .toList();
  }
  if (filter == null || filter.isEmpty) return events;

  if (filter.category != null && filter.category!.isNotEmpty) {
    events = events.where((e) => e.category == filter.category).toList();
  }
  if (filter.city != null && filter.city!.isNotEmpty) {
    final targetCity = filter.city!.toLowerCase();
    events = events
        .where((e) => e.city.toLowerCase() == targetCity)
        .toList();
  }
  if (filter.startDateFrom != null) {
    events = events
        .where((e) => !e.startDate.isBefore(filter.startDateFrom!))
        .toList();
  }
  if (filter.startDateTo != null) {
    events = events
        .where((e) => !e.startDate.isAfter(filter.startDateTo!))
        .toList();
  }
  if (filter.searchQuery != null && filter.searchQuery!.trim().isNotEmpty) {
    final q = filter.searchQuery!.trim().toLowerCase();
    events = events
        .where(
          (e) =>
              e.name.toLowerCase().contains(q) ||
              e.organizerName.toLowerCase().contains(q) ||
              e.location.toLowerCase().contains(q) ||
              e.city.toLowerCase().contains(q),
        )
        .toList();
  }
  if (filter.minPrice != null || filter.maxPrice != null) {
    events = events.where((e) {
      final lowest = e.lowestPrice;
      if (lowest == null) return false;
      if (filter.minPrice != null && lowest < filter.minPrice!) return false;
      if (filter.maxPrice != null && lowest > filter.maxPrice!) return false;
      return true;
    }).toList();
  }
  return events;
}

/// Implementasi [EventRepository] berbasis [LocalDemoStore] untuk Mode Demo Gratis.
class DemoEventRepository implements EventRepository {
  final LocalDemoStore _store;

  DemoEventRepository({LocalDemoStore? store})
      : _store = store ?? LocalDemoStore.instance;

  @override
  Future<List<EventModel>> getEvents({
    EventFilter? filter,
    DocumentSnapshot? startAfter,
  }) async {
    return applyEventFilter(_store.allEvents, filter);
  }

  @override
  Future<EventPageResult> getEventsPage({
    EventFilter? filter,
    DocumentSnapshot? startAfter,
    int pageSize = 20,
  }) async {
    final all = await getEvents(filter: filter);
    return EventPageResult(events: all, lastRawDocument: null, hasMore: false);
  }

  @override
  Future<EventModel> getEventById(String eventId) async {
    final event = _store.getEvent(eventId);
    if (event == null) {
      throw const ServerException('Acara tidak ditemukan.');
    }
    return event;
  }

  @override
  Stream<EventModel> watchEvent(String eventId) {
    return _store.watchEvent(eventId);
  }

  @override
  Future<String> createEvent(EventModel event) async {
    final id = 'evt-${_store.newId().substring(0, 8)}';
    final now = DateTime.now();
    final syncedTypes = event.ticketTypes
        .asMap()
        .entries
        .map(
          (e) => e.value.copyWith(
            id: e.value.id.isNotEmpty && !e.value.id.startsWith('temp')
                ? e.value.id
                : 'tt-${id.substring(4)}-${e.key + 1}',
            eventId: id,
          ),
        )
        .toList();

    final created = event.copyWith(
      id: id,
      ticketTypes: syncedTypes,
      createdAt: now,
      updatedAt: now,
    );
    _store.upsertEvent(created);
    return id;
  }

  @override
  Future<void> updateEvent(String eventId, EventModel event) async {
    final existing = _store.getEvent(eventId);
    if (existing == null) {
      throw const ServerException('Acara tidak ditemukan.');
    }

    // Pertahankan angka sold dan reserved yang sudah berjalan serta validasi kuota
    final existingMap = {for (final t in existing.ticketTypes) t.id: t};
    final incomingIds = event.ticketTypes.map((t) => t.id).toSet();
    for (final prev in existing.ticketTypes) {
      if (!incomingIds.contains(prev.id) && (prev.sold + prev.reserved) > 0) {
        throw const ValidationException(
          'Jenis tiket yang sudah terjual atau dipesan tidak dapat dihapus.',
        );
      }
    }

    final mergedTypes = event.ticketTypes.map((tt) {
      final prev = existingMap[tt.id];
      final merged = prev == null
          ? tt.copyWith(eventId: eventId)
          : tt.copyWith(
              eventId: eventId,
              sold: prev.sold,
              reserved: prev.reserved,
            );
      if (merged.quota < merged.sold + merged.reserved) {
        throw ValidationException(
          'Kuota "${merged.name}" minimal ${merged.sold + merged.reserved} sesuai tiket terjual/dipesan.',
        );
      }
      return merged;
    }).toList();

    _store.upsertEvent(
      event.copyWith(
        id: eventId,
        ticketTypes: mergedTypes,
        updatedAt: DateTime.now(),
      ),
    );
  }

  @override
  Future<void> cancelEvent(String eventId) async {
    final existing = _store.getEvent(eventId);
    if (existing == null) {
      throw const ServerException('Acara tidak ditemukan.');
    }
    final resetTypes = existing.ticketTypes
        .map((tt) => tt.copyWith(reserved: 0))
        .toList();
    _store.upsertEvent(
      existing.copyWith(
        status: EventStatus.dibatalkan,
        ticketTypes: resetTypes,
        updatedAt: DateTime.now(),
      ),
    );

    final seatMap = _store.getSeatMap(eventId);
    if (seatMap != null) {
      final releasedSeats = seatMap.seats
          .map((s) => s.copyWith(status: SeatStatus.tersedia))
          .toList();
      _store.upsertSeatMap(seatMap.copyWith(seats: releasedSeats));
    }

    // Batalkan semua booking aktif/menunggu untuk acara ini & kirim notifikasi
    final bookings = _store.getEventBookings(eventId);
    final now = DateTime.now();
    for (final b in bookings) {
      if (b.status == BookingStatus.berhasil ||
          b.status == BookingStatus.menungguPembayaran) {
        _store.upsertBooking(
          b.copyWith(status: BookingStatus.dibatalkan, cancelledAt: now),
        );
        for (final code in b.ticketCodes) {
          final ticket = _store.getTicket(code);
          if (ticket != null) {
            _store.upsertTicket(
              ticket.copyWith(status: TicketStatus.dibatalkan),
            );
          }
        }
        _store.addNotification(
          NotificationModel(
            id: 'notif-${_store.newId().substring(0, 8)}',
            userId: b.userId,
            title: 'Acara Dibatalkan',
            body:
                'Mohon maaf, acara "${existing.name}" telah dibatalkan oleh penyelenggara.',
            type: 'event_cancelled',
            targetRoute: '/tiket/${b.id}',
            targetId: b.id,
            createdAt: now,
          ),
        );
      }
    }
  }

  @override
  Future<List<EventModel>> getOrganizerEvents(String organizerId) async {
    final list = _store.allEvents
        .where((e) => e.organizerId == organizerId)
        .toList()
      ..sort((a, b) => b.startDate.compareTo(a.startDate));
    return list;
  }
}
