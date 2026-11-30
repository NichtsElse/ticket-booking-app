import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uuid/uuid.dart';

import '../../../core/exceptions/app_exception.dart';
import '../../../shared/models/booking_model.dart';
import '../../../shared/models/enums.dart';
import '../../../shared/models/event_model.dart';
import '../../../shared/models/seat_map_model.dart';
import '../../../shared/models/ticket_model.dart';
import '../../../shared/services/ticket_cache_service.dart';
import '../domain/booking_repository.dart';

/// Implementasi [BookingRepository] menggunakan Cloud Firestore (Spark Free Tier).
///
/// Seluruh transaksi stok (`reserved` / `sold`), kursi, dan penerbitan tiket
/// dijalankan secara atomik tanpa memerlukan Cloud Functions berbayar.
class FirestoreBookingRepository implements BookingRepository {
  final FirebaseFirestore _firestore;
  final TicketCacheService _cacheService;
  final Uuid _uuid;

  FirestoreBookingRepository({
    FirebaseFirestore? firestore,
    TicketCacheService? cacheService,
    Uuid? uuid,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _cacheService = cacheService ?? TicketCacheService(),
        _uuid = uuid ?? const Uuid();

  @override
  Future<BookingModel> createBooking(BookingModel booking) async {
    try {
      late BookingModel createdBooking;

      await _firestore.runTransaction((transaction) async {
        final eventRef = _firestore.collection('events').doc(booking.eventId);
        final eventSnap = await transaction.get(eventRef);
        if (!eventSnap.exists) {
          throw const TicketUnavailableException('Acara tidak ditemukan.');
        }

        final event = EventModel.fromFirestore(eventSnap);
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
            'Tiket tidak tersedia dalam jumlah yang diminta. '
            'Tersisa: ${ticketType.available} tiket.',
          );
        }

        // Validasi & kunci kursi jika ada
        SeatMapModel? updatedSeatMap;
        DocumentReference<Map<String, dynamic>>? seatMapRef;
        if (booking.seatNumbers != null && booking.seatNumbers!.isNotEmpty) {
          seatMapRef = _firestore.collection('seat_maps').doc(event.id);
          final seatSnap = await transaction.get(seatMapRef);
          if (seatSnap.exists) {
            final seatMap = SeatMapModel.fromFirestore(seatSnap);
            final requested = booking.seatNumbers!.toSet();
            for (final code in requested) {
              final s = seatMap.findSeat(code);
              if (s == null || s.status == SeatStatus.terisi) {
                throw TicketUnavailableException(
                  'Kursi $code sudah tidak tersedia. Silakan pilih kursi lain.',
                );
              }
            }
            updatedSeatMap = seatMap.copyWith(
              seats: seatMap.seats.map((s) {
                if (requested.contains(s.seatNumber)) {
                  return s.copyWith(status: SeatStatus.terisi);
                }
                return s;
              }).toList(),
            );
          }
        }

        final now = DateTime.now();
        final isFree = booking.totalAmount <= 0;
        final bookingRef = _firestore.collection('bookings').doc();
        final ticketCodes = isFree
            ? List.generate(booking.quantity, (_) => _uuid.v4())
            : const <String>[];

        final updatedTypes = [...event.ticketTypes];
        updatedTypes[ttIndex] = ticketType.copyWith(
          sold: isFree ? ticketType.sold + booking.quantity : ticketType.sold,
          reserved: isFree
              ? ticketType.reserved
              : ticketType.reserved + booking.quantity,
        );

        transaction.update(eventRef, {
          'ticketTypes': updatedTypes.map((t) => t.toMap()).toList(),
          'updatedAt': Timestamp.fromDate(now),
        });

        if (updatedSeatMap != null && seatMapRef != null) {
          transaction.update(seatMapRef, updatedSeatMap.toFirestore());
        }

        final eventLocation = '${event.location}, ${event.city}';
        final bookingToSave = booking.copyWith(
          id: bookingRef.id,
          eventDate: booking.eventDate ?? event.startDate,
          eventLocation: booking.eventLocation ?? eventLocation,
          eventBannerUrl: booking.eventBannerUrl ?? event.bannerUrl,
          status:
              isFree ? BookingStatus.berhasil : BookingStatus.menungguPembayaran,
          ticketCodes: ticketCodes,
          paymentMethod: isFree ? 'Tiket Gratis' : booking.paymentMethod,
          createdAt: now,
          expiresAt: isFree ? null : now.add(const Duration(minutes: 15)),
          paidAt: isFree ? now : null,
          clearExpiresAt: isFree,
        );

        transaction.set(bookingRef, bookingToSave.toFirestore());

        if (isFree) {
          for (var i = 0; i < ticketCodes.length; i++) {
            final seat = (bookingToSave.seatNumbers != null &&
                    i < bookingToSave.seatNumbers!.length)
                ? bookingToSave.seatNumbers![i]
                : null;
            final ticket = TicketModel(
              code: ticketCodes[i],
              bookingId: bookingToSave.id,
              userId: bookingToSave.userId,
              eventId: bookingToSave.eventId,
              eventName: bookingToSave.eventName,
              eventDate: event.startDate,
              eventLocation: eventLocation,
              ticketTypeName: bookingToSave.ticketTypeName,
              seatNumber: seat,
              status: TicketStatus.aktif,
              issuedAt: now,
            );
            transaction.set(
              _firestore.collection('tickets').doc(ticket.code),
              ticket.toFirestore(),
            );
          }
        }

        createdBooking = bookingToSave;
      });

      if (createdBooking.status == BookingStatus.berhasil) {
        await _cacheService.saveTicket(createdBooking);
      }

      return createdBooking;
    } on FirebaseException catch (e) {
      throw ServerException(e.message ?? 'Gagal membuat pemesanan.');
    } on AppException {
      rethrow;
    } catch (_) {
      throw const ServerException('Terjadi kesalahan saat membuat pemesanan.');
    }
  }

  @override
  Future<void> updateBookingStatus(
    String bookingId,
    BookingStatus status,
  ) async {
    try {
      final now = DateTime.now();
      final updates = <String, dynamic>{
        'status': status.value,
        'updatedAt': Timestamp.fromDate(now),
      };
      if (status == BookingStatus.berhasil) {
        updates['paidAt'] = Timestamp.fromDate(now);
      } else if (status == BookingStatus.dibatalkan ||
          status == BookingStatus.kadaluarsa) {
        updates['cancelledAt'] = Timestamp.fromDate(now);
      }

      await _firestore.collection('bookings').doc(bookingId).update(updates);
    } on FirebaseException catch (e) {
      throw ServerException(
        e.message ?? 'Gagal memperbarui status pemesanan.',
      );
    } catch (e) {
      if (e is AppException) rethrow;
      throw const ServerException(
        'Terjadi kesalahan saat memperbarui status pemesanan.',
      );
    }
  }

  @override
  Future<List<BookingModel>> getUserBookings(String userId) async {
    try {
      final snapshot = await _firestore
          .collection('bookings')
          .where('userId', isEqualTo: userId)
          .get();

      final bookings = snapshot.docs
          .map((doc) => BookingModel.fromFirestore(doc))
          .toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

      // Lazy auto-expiration untuk booking yang sudah lewat 15 menit
      for (var i = 0; i < bookings.length; i++) {
        final b = bookings[i];
        if (b.status == BookingStatus.menungguPembayaran && b.isExpired) {
          await _expireBookingIfNeeded(b.id);
          bookings[i] = b.copyWith(
            status: BookingStatus.kadaluarsa,
            cancelledAt: DateTime.now(),
          );
        } else if (b.status == BookingStatus.berhasil) {
          await _cacheService.saveTicket(b);
        }
      }

      return bookings;
    } on FirebaseException catch (e) {
      throw ServerException(
        e.message ?? 'Gagal mengambil riwayat pemesanan.',
      );
    } catch (e) {
      if (e is AppException) rethrow;
      throw const ServerException(
        'Terjadi kesalahan saat mengambil riwayat pemesanan.',
      );
    }
  }

  @override
  Future<List<BookingModel>> getEventBookings(String eventId) async {
    try {
      final snapshot = await _firestore
          .collection('bookings')
          .where('eventId', isEqualTo: eventId)
          .get();

      final list = snapshot.docs
          .map((doc) => BookingModel.fromFirestore(doc))
          .toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    } on FirebaseException catch (e) {
      throw ServerException(e.message ?? 'Gagal mengambil data pemesanan acara.');
    } catch (e) {
      if (e is AppException) rethrow;
      throw const ServerException(
        'Terjadi kesalahan saat mengambil data pemesanan acara.',
      );
    }
  }

  @override
  Future<List<TicketModel>> getBookingTickets(String bookingId) async {
    try {
      final snapshot = await _firestore
          .collection('tickets')
          .where('bookingId', isEqualTo: bookingId)
          .get();
      return snapshot.docs.map((d) => TicketModel.fromFirestore(d)).toList();
    } on FirebaseException catch (e) {
      throw ServerException(e.message ?? 'Gagal mengambil tiket pemesanan.');
    } catch (_) {
      throw const ServerException('Terjadi kesalahan saat mengambil tiket.');
    }
  }

  @override
  Stream<BookingModel> watchBooking(String bookingId) {
    return _firestore
        .collection('bookings')
        .doc(bookingId)
        .snapshots()
        .asyncMap((doc) async {
      if (!doc.exists) {
        throw const ServerException('Pemesanan tidak ditemukan.');
      }
      final booking = BookingModel.fromFirestore(doc);
      if (booking.status == BookingStatus.menungguPembayaran &&
          booking.isExpired) {
        await _expireBookingIfNeeded(booking.id);
        return booking.copyWith(
          status: BookingStatus.kadaluarsa,
          cancelledAt: DateTime.now(),
        );
      }
      if (booking.status == BookingStatus.berhasil) {
        await _cacheService.saveTicket(booking);
      }
      return booking;
    }).handleError((Object error) {
      if (error is FirebaseException) {
        throw ServerException(
          error.message ?? 'Gagal memantau data pemesanan.',
        );
      }
      if (error is AppException) throw error;
      throw const ServerException(
        'Terjadi kesalahan saat memantau data pemesanan.',
      );
    });
  }

  Future<void> _expireBookingIfNeeded(String bookingId) async {
    try {
      await _releaseBookingStock(
        bookingId: bookingId,
        targetStatus: BookingStatus.kadaluarsa,
      );
    } catch (_) {
      // Abaikan jika sudah diproses oleh sesi lain
    }
  }

  @override
  Future<void> cancelBooking(String bookingId) async {
    try {
      await _releaseBookingStock(
        bookingId: bookingId,
        targetStatus: BookingStatus.dibatalkan,
      );
      await _cacheService.deleteTicket(bookingId);
    } on FirebaseException catch (e) {
      throw ServerException(e.message ?? 'Gagal membatalkan pemesanan.');
    } on AppException {
      rethrow;
    } catch (_) {
      throw const ServerException(
        'Terjadi kesalahan saat membatalkan pemesanan.',
      );
    }
  }

  Future<void> _releaseBookingStock({
    required String bookingId,
    required BookingStatus targetStatus,
  }) async {
    await _firestore.runTransaction((transaction) async {
      final bookingRef = _firestore.collection('bookings').doc(bookingId);
      final bookingSnap = await transaction.get(bookingRef);
      if (!bookingSnap.exists) {
        throw const BookingCancellationException('Pemesanan tidak ditemukan.');
      }

      final booking = BookingModel.fromFirestore(bookingSnap);
      if (targetStatus == BookingStatus.kadaluarsa &&
          booking.status != BookingStatus.menungguPembayaran) {
        return;
      }
      if (booking.status != BookingStatus.berhasil &&
          booking.status != BookingStatus.menungguPembayaran) {
        throw BookingCancellationException(
          'Pemesanan dengan status "${booking.status.value}" tidak dapat dibatalkan.',
        );
      }

      final eventRef = _firestore.collection('events').doc(booking.eventId);
      final eventSnap = await transaction.get(eventRef);
      final event = eventSnap.exists ? EventModel.fromFirestore(eventSnap) : null;
      final now = DateTime.now();

      if (targetStatus == BookingStatus.dibatalkan &&
          booking.status == BookingStatus.berhasil) {
        for (final code in booking.ticketCodes) {
          final tSnap =
              await transaction.get(_firestore.collection('tickets').doc(code));
          if (tSnap.exists) {
            final t = TicketModel.fromFirestore(tSnap);
            if (t.status == TicketStatus.sudahDigunakan) {
              throw const BookingCancellationException(
                'Pemesanan tidak dapat dibatalkan karena tiket sudah digunakan.',
              );
            }
          }
        }
        final startDate = event?.startDate ?? booking.eventDate;
        if (startDate != null &&
            startDate.difference(now) < const Duration(hours: 24)) {
          throw const BookingCancellationException(
            'Pembatalan tiket hanya dapat dilakukan maksimal 24 jam sebelum acara dimulai.',
          );
        }
      }

      SeatMapModel? updatedSeatMap;
      DocumentReference<Map<String, dynamic>>? seatMapRef;
      if (booking.seatNumbers != null && booking.seatNumbers!.isNotEmpty) {
        seatMapRef = _firestore.collection('seat_maps').doc(booking.eventId);
        final seatSnap = await transaction.get(seatMapRef);
        if (seatSnap.exists) {
          final seatMap = SeatMapModel.fromFirestore(seatSnap);
          final toRelease = booking.seatNumbers!.toSet();
          updatedSeatMap = seatMap.copyWith(
            seats: seatMap.seats.map((s) {
              if (toRelease.contains(s.seatNumber)) {
                return s.copyWith(status: SeatStatus.tersedia);
              }
              return s;
            }).toList(),
          );
        }
      }

      if (event != null) {
        final updatedTypes = event.ticketTypes.map((tt) {
          if (tt.id != booking.ticketTypeId) return tt;
          if (booking.status == BookingStatus.menungguPembayaran) {
            return tt.copyWith(
              reserved: (tt.reserved - booking.quantity).clamp(0, tt.quota),
            );
          } else {
            return tt.copyWith(
              sold: (tt.sold - booking.quantity).clamp(0, tt.quota),
            );
          }
        }).toList();
        transaction.update(eventRef, {
          'ticketTypes': updatedTypes.map((t) => t.toMap()).toList(),
          'updatedAt': Timestamp.fromDate(now),
        });
      }

      if (updatedSeatMap != null && seatMapRef != null) {
        transaction.update(seatMapRef, updatedSeatMap.toFirestore());
      }

      for (final code in booking.ticketCodes) {
        transaction.update(_firestore.collection('tickets').doc(code), {
          'status': TicketStatus.dibatalkan.value,
        });
      }

      transaction.update(bookingRef, {
        'status': targetStatus.value,
        'cancelledAt': Timestamp.fromDate(now),
        'updatedAt': Timestamp.fromDate(now),
      });
    });
  }

  @override
  Future<BookingModel> confirmPayment(
    String bookingId, {
    String paymentMethod = 'QRIS',
  }) async {
    try {
      late BookingModel updatedBooking;

      await _firestore.runTransaction((transaction) async {
        final bookingRef = _firestore.collection('bookings').doc(bookingId);
        final bookingSnap = await transaction.get(bookingRef);
        if (!bookingSnap.exists) {
          throw const ServerException('Pemesanan tidak ditemukan.');
        }

        final booking = BookingModel.fromFirestore(bookingSnap);
        if (booking.status == BookingStatus.berhasil) {
          updatedBooking = booking;
          return;
        }
        if (booking.status == BookingStatus.kadaluarsa || booking.isExpired) {
          throw const BookingExpiredException();
        }
        if (booking.status != BookingStatus.menungguPembayaran) {
          throw const BookingCancellationException(
            'Pemesanan tidak dalam status menunggu pembayaran.',
          );
        }

        final eventRef = _firestore.collection('events').doc(booking.eventId);
        final eventSnap = await transaction.get(eventRef);
        final event = eventSnap.exists ? EventModel.fromFirestore(eventSnap) : null;

        final now = DateTime.now();
        final ticketCodes = List.generate(booking.quantity, (_) => _uuid.v4());
        final eventDate = booking.eventDate ?? event?.startDate ?? now;
        final eventLocation = booking.eventLocation ??
            (event != null ? '${event.location}, ${event.city}' : '');

        if (event != null) {
          final updatedTypes = event.ticketTypes.map((tt) {
            if (tt.id != booking.ticketTypeId) return tt;
            return tt.copyWith(
              reserved: (tt.reserved - booking.quantity).clamp(0, tt.quota),
              sold: tt.sold + booking.quantity,
            );
          }).toList();
          transaction.update(eventRef, {
            'ticketTypes': updatedTypes.map((t) => t.toMap()).toList(),
            'updatedAt': Timestamp.fromDate(now),
          });
        }

        transaction.update(bookingRef, {
          'status': BookingStatus.berhasil.value,
          'paidAt': Timestamp.fromDate(now),
          'ticketCodes': ticketCodes,
          'paymentMethod': paymentMethod,
          'eventDate': Timestamp.fromDate(eventDate),
          'eventLocation': eventLocation,
          'updatedAt': Timestamp.fromDate(now),
        });

        for (var i = 0; i < ticketCodes.length; i++) {
          final seat = (booking.seatNumbers != null &&
                  i < booking.seatNumbers!.length)
              ? booking.seatNumbers![i]
              : null;
          final ticket = TicketModel(
            code: ticketCodes[i],
            bookingId: booking.id,
            userId: booking.userId,
            eventId: booking.eventId,
            eventName: booking.eventName,
            eventDate: eventDate,
            eventLocation: eventLocation,
            ticketTypeName: booking.ticketTypeName,
            seatNumber: seat,
            status: TicketStatus.aktif,
            issuedAt: now,
          );
          transaction.set(
            _firestore.collection('tickets').doc(ticket.code),
            ticket.toFirestore(),
          );
        }

        final paymentRef = _firestore.collection('payments').doc();
        transaction.set(paymentRef, {
          'bookingId': booking.id,
          'userId': booking.userId,
          'amount': booking.totalAmount,
          'method': paymentMethod,
          'midtransOrderId': 'FREE-${booking.id.toUpperCase()}',
          'status': 'settlement',
          'createdAt': Timestamp.fromDate(now),
          'settledAt': Timestamp.fromDate(now),
        });

        final notifRef = _firestore.collection('notifications').doc();
        transaction.set(notifRef, {
          'userId': booking.userId,
          'title': 'Pembayaran Berhasil!',
          'body':
              '${booking.quantity} tiket ${booking.ticketTypeName} untuk ${booking.eventName} sudah siap.',
          'type': 'booking_success',
          'targetRoute': '/tiket/${booking.id}',
          'targetId': booking.id,
          'isRead': false,
          'createdAt': Timestamp.fromDate(now),
        });

        updatedBooking = booking.copyWith(
          status: BookingStatus.berhasil,
          paidAt: now,
          ticketCodes: ticketCodes,
          paymentMethod: paymentMethod,
          eventDate: eventDate,
          eventLocation: eventLocation,
        );
      });

      await _cacheService.saveTicket(updatedBooking);
      return updatedBooking;
    } on FirebaseException catch (e) {
      throw ServerException(e.message ?? 'Gagal mengkonfirmasi pembayaran.');
    } on AppException {
      rethrow;
    } catch (_) {
      throw const ServerException(
        'Terjadi kesalahan saat mengkonfirmasi pembayaran.',
      );
    }
  }

  @override
  Future<void> confirmDemoPayment(String bookingId) =>
      confirmPayment(bookingId, paymentMethod: 'QRIS');
}
