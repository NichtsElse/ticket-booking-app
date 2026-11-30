import '../../../core/exceptions/app_exception.dart';
import '../../../shared/models/booking_model.dart';
import '../../../shared/models/enums.dart';
import '../../../shared/models/notification_model.dart';
import '../../../shared/models/payment_model.dart';
import '../../../shared/models/ticket_model.dart';
import '../../../shared/services/local_demo_store.dart';
import '../../../shared/services/ticket_cache_service.dart';
import '../domain/booking_repository.dart';

/// Implementasi [BookingRepository] berbasis [LocalDemoStore] untuk Mode Demo Gratis.
class DemoBookingRepository implements BookingRepository {
  final LocalDemoStore _store;
  final TicketCacheService _cacheService;

  DemoBookingRepository({
    LocalDemoStore? store,
    TicketCacheService? cacheService,
  })  : _store = store ?? LocalDemoStore.instance,
        _cacheService = cacheService ?? TicketCacheService();

  @override
  Future<BookingModel> createBooking(BookingModel booking) async {
    final event = _store.getEvent(booking.eventId);
    if (event == null) {
      throw const TicketUnavailableException('Acara tidak ditemukan.');
    }
    if (event.organizerId == booking.userId) {
      throw const TicketUnavailableException(
        'Penyelenggara tidak dapat membeli tiket acaranya sendiri.',
      );
    }
    if (event.status == EventStatus.dibatalkan ||
        event.status == EventStatus.selesai) {
      throw const TicketUnavailableException(
        'Pemesanan tidak tersedia untuk acara ini.',
      );
    }

    final ttIndex =
        event.ticketTypes.indexWhere((t) => t.id == booking.ticketTypeId);
    if (ttIndex < 0) {
      throw const TicketUnavailableException('Jenis tiket tidak ditemukan.');
    }

    final ticketType = event.ticketTypes[ttIndex];
    if (ticketType.available < booking.quantity) {
      throw TicketUnavailableException(
        'Tiket tidak tersedia dalam jumlah yang diminta. Tersisa: ${ticketType.available} tiket.',
      );
    }

    // Validasi & kunci kursi jika ada seatNumbers
    if (booking.seatNumbers != null && booking.seatNumbers!.isNotEmpty) {
      final seatMap = _store.getSeatMap(event.id);
      if (seatMap != null) {
        final requested = booking.seatNumbers!.toSet();
        for (final code in requested) {
          final seat = seatMap.findSeat(code);
          if (seat == null || seat.status == SeatStatus.terisi) {
            throw TicketUnavailableException(
              'Kursi $code sudah tidak tersedia. Silakan pilih kursi lain.',
            );
          }
        }
        final updatedSeats = seatMap.seats.map((s) {
          if (requested.contains(s.seatNumber)) {
            return s.copyWith(status: SeatStatus.terisi);
          }
          return s;
        }).toList();
        _store.upsertSeatMap(seatMap.copyWith(seats: updatedSeats));
      }
    }

    final now = DateTime.now();
    final isFree = booking.totalAmount <= 0;
    final bookingId = 'bkg-${_store.newId().substring(0, 8)}';

    // Update stok jenis tiket
    final updatedTypes = [...event.ticketTypes];
    updatedTypes[ttIndex] = ticketType.copyWith(
      sold: isFree ? ticketType.sold + booking.quantity : ticketType.sold,
      reserved: isFree
          ? ticketType.reserved
          : ticketType.reserved + booking.quantity,
    );
    _store.upsertEvent(event.copyWith(ticketTypes: updatedTypes));

    final ticketCodes = isFree
        ? List.generate(booking.quantity, (_) => _store.newId())
        : const <String>[];

    final created = booking.copyWith(
      id: bookingId,
      eventDate: booking.eventDate ?? event.startDate,
      eventLocation:
          booking.eventLocation ?? '${event.location}, ${event.city}',
      eventBannerUrl: booking.eventBannerUrl ?? event.bannerUrl,
      status: isFree ? BookingStatus.berhasil : BookingStatus.menungguPembayaran,
      ticketCodes: ticketCodes,
      paymentMethod: isFree ? 'Tiket Gratis' : booking.paymentMethod,
      createdAt: now,
      expiresAt: isFree ? null : now.add(const Duration(minutes: 15)),
      paidAt: isFree ? now : null,
      clearExpiresAt: isFree,
    );

    _store.upsertBooking(created);

    if (isFree) {
      for (var i = 0; i < ticketCodes.length; i++) {
        final seat = (created.seatNumbers != null &&
                i < created.seatNumbers!.length)
            ? created.seatNumbers![i]
            : null;
        _store.upsertTicket(
          TicketModel(
            code: ticketCodes[i],
            bookingId: created.id,
            userId: created.userId,
            eventId: created.eventId,
            eventName: created.eventName,
            eventDate: created.eventDate ?? event.startDate,
            eventLocation:
                created.eventLocation ?? '${event.location}, ${event.city}',
            ticketTypeName: created.ticketTypeName,
            seatNumber: seat,
            status: TicketStatus.aktif,
            issuedAt: now,
          ),
        );
      }
      await _cacheService.saveTicket(created);
      _store.addNotification(
        NotificationModel(
          id: 'notif-${_store.newId().substring(0, 8)}',
          userId: created.userId,
          title: 'Tiket Gratis Diterbitkan!',
          body:
              '${created.quantity} tiket ${created.ticketTypeName} untuk ${created.eventName} sudah aktif.',
          type: 'booking_success',
          targetRoute: '/tiket/${created.id}',
          targetId: created.id,
          createdAt: now,
        ),
      );
    }

    return created;
  }

  @override
  Future<void> updateBookingStatus(
    String bookingId,
    BookingStatus status,
  ) async {
    final existing = _store.getBooking(bookingId);
    if (existing == null) {
      throw const ServerException('Pemesanan tidak ditemukan.');
    }
    final now = DateTime.now();
    _store.upsertBooking(
      existing.copyWith(
        status: status,
        paidAt: status == BookingStatus.berhasil ? now : existing.paidAt,
        cancelledAt: (status == BookingStatus.dibatalkan ||
                status == BookingStatus.kadaluarsa)
            ? now
            : existing.cancelledAt,
      ),
    );
  }

  @override
  Future<List<BookingModel>> getUserBookings(String userId) async {
    return _store.getUserBookings(userId);
  }

  @override
  Future<List<BookingModel>> getEventBookings(String eventId) async {
    return _store.getEventBookings(eventId);
  }

  @override
  Future<List<TicketModel>> getBookingTickets(String bookingId) async {
    return _store.getTicketsForBooking(bookingId);
  }

  @override
  Stream<BookingModel> watchBooking(String bookingId) {
    return _store.watchBooking(bookingId);
  }

  @override
  Future<void> cancelBooking(String bookingId) async {
    final existing = _store.getBooking(bookingId);
    if (existing == null) {
      throw const BookingCancellationException('Pemesanan tidak ditemukan.');
    }
    if (existing.status != BookingStatus.berhasil &&
        existing.status != BookingStatus.menungguPembayaran) {
      throw BookingCancellationException(
        'Pemesanan dengan status "${existing.status.value}" tidak dapat dibatalkan.',
      );
    }

    final now = DateTime.now();
    final event = _store.getEvent(existing.eventId);

    if (existing.status == BookingStatus.berhasil) {
      final hasUsedTicket = existing.ticketCodes.any(
        (code) => _store.getTicket(code)?.status == TicketStatus.sudahDigunakan,
      );
      if (hasUsedTicket) {
        throw const BookingCancellationException(
          'Pemesanan tidak dapat dibatalkan karena tiket sudah digunakan.',
        );
      }

      final startDate = event?.startDate ?? existing.eventDate;
      if (startDate != null &&
          startDate.difference(now) < const Duration(hours: 24)) {
        throw const BookingCancellationException(
          'Pembatalan tiket hanya dapat dilakukan maksimal 24 jam sebelum acara dimulai.',
        );
      }
    }

    if (event != null) {
      final updatedTypes = event.ticketTypes.map((tt) {
        if (tt.id != existing.ticketTypeId) return tt;
        if (existing.status == BookingStatus.menungguPembayaran) {
          return tt.copyWith(
            reserved: (tt.reserved - existing.quantity).clamp(0, tt.quota),
          );
        } else {
          return tt.copyWith(
            sold: (tt.sold - existing.quantity).clamp(0, tt.quota),
          );
        }
      }).toList();
      _store.upsertEvent(event.copyWith(ticketTypes: updatedTypes));
    }

    // Bebaskan kursi
    if (existing.seatNumbers != null && existing.seatNumbers!.isNotEmpty) {
      final seatMap = _store.getSeatMap(existing.eventId);
      if (seatMap != null) {
        final released = seatMap.seats.map((s) {
          if (existing.seatNumbers!.contains(s.seatNumber)) {
            return s.copyWith(status: SeatStatus.tersedia);
          }
          return s;
        }).toList();
        _store.upsertSeatMap(seatMap.copyWith(seats: released));
      }
    }

    // Nonaktifkan dokumen tiket yang sudah terbit
    for (final code in existing.ticketCodes) {
      final t = _store.getTicket(code);
      if (t != null) {
        _store.upsertTicket(t.copyWith(status: TicketStatus.dibatalkan));
      }
    }

    _store.upsertBooking(
      existing.copyWith(
        status: BookingStatus.dibatalkan,
        cancelledAt: now,
      ),
    );
    await _cacheService.deleteTicket(bookingId);
  }

  @override
  Future<BookingModel> confirmPayment(
    String bookingId, {
    String paymentMethod = 'QRIS',
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 350));
    final existing = _store.getBooking(bookingId);
    if (existing == null) {
      throw const ServerException('Pemesanan tidak ditemukan.');
    }
    if (existing.status == BookingStatus.berhasil) {
      return existing;
    }
    if (existing.status == BookingStatus.kadaluarsa || existing.isExpired) {
      throw const BookingExpiredException();
    }
    if (existing.status != BookingStatus.menungguPembayaran) {
      throw const BookingCancellationException(
        'Pemesanan tidak lagi dalam status menunggu pembayaran.',
      );
    }

    final now = DateTime.now();
    final event = _store.getEvent(existing.eventId);

    if (event != null) {
      final updatedTypes = event.ticketTypes.map((tt) {
        if (tt.id != existing.ticketTypeId) return tt;
        return tt.copyWith(
          reserved: (tt.reserved - existing.quantity).clamp(0, tt.quota),
          sold: tt.sold + existing.quantity,
        );
      }).toList();
      _store.upsertEvent(event.copyWith(ticketTypes: updatedTypes));
    }

    final ticketCodes = List.generate(existing.quantity, (_) => _store.newId());
    final eventDate = existing.eventDate ?? event?.startDate ?? now;
    final eventLocation = existing.eventLocation ??
        (event != null ? '${event.location}, ${event.city}' : '');

    final updated = existing.copyWith(
      status: BookingStatus.berhasil,
      paidAt: now,
      ticketCodes: ticketCodes,
      paymentMethod: paymentMethod,
      eventDate: eventDate,
      eventLocation: eventLocation,
    );

    _store.upsertBooking(updated);

    for (var i = 0; i < ticketCodes.length; i++) {
      final seat = (updated.seatNumbers != null &&
              i < updated.seatNumbers!.length)
          ? updated.seatNumbers![i]
          : null;
      _store.upsertTicket(
        TicketModel(
          code: ticketCodes[i],
          bookingId: updated.id,
          userId: updated.userId,
          eventId: updated.eventId,
          eventName: updated.eventName,
          eventDate: eventDate,
          eventLocation: eventLocation,
          ticketTypeName: updated.ticketTypeName,
          seatNumber: seat,
          status: TicketStatus.aktif,
          issuedAt: now,
        ),
      );
    }

    _store.upsertPayment(
      PaymentModel(
        id: 'pay-${_store.newId().substring(0, 8)}',
        bookingId: updated.id,
        userId: updated.userId,
        amount: updated.totalAmount,
        method: paymentMethod,
        midtransOrderId: 'FREE-${updated.id.toUpperCase()}',
        status: 'settlement',
        createdAt: now,
        settledAt: now,
      ),
    );

    await _cacheService.saveTicket(updated);

    _store.addNotification(
      NotificationModel(
        id: 'notif-${_store.newId().substring(0, 8)}',
        userId: updated.userId,
        title: 'Pembayaran Berhasil!',
        body:
            '${updated.quantity} tiket ${updated.ticketTypeName} untuk ${updated.eventName} sudah siap.',
        type: 'booking_success',
        targetRoute: '/tiket/${updated.id}',
        targetId: updated.id,
        createdAt: now,
      ),
    );

    return updated;
  }

  @override
  Future<void> confirmDemoPayment(String bookingId) =>
      confirmPayment(bookingId, paymentMethod: 'QRIS');
}
