import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/exceptions/app_exception.dart';
import '../../../shared/models/booking_model.dart';
import '../../../shared/models/enums.dart';
import '../domain/booking_repository.dart';

/// Implementasi [BookingRepository] menggunakan Cloud Firestore.
///
/// Menggunakan Firestore Transaction untuk operasi pembuatan pemesanan
/// guna mencegah overselling (race condition pada stok tiket).
///
/// Koleksi Firestore: `bookings/{bookingId}`
class FirestoreBookingRepository implements BookingRepository {
  final FirebaseFirestore _firestore;

  FirestoreBookingRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  @override
  Future<BookingModel> createBooking(BookingModel booking) async {
    try {
      late BookingModel createdBooking;

      await _firestore.runTransaction((transaction) async {
        // Referensi dokumen jenis tiket
        final ticketTypeRef = _firestore
            .collection('events')
            .doc(booking.eventId)
            .collection('ticketTypes')
            .doc(booking.ticketTypeId);

        // Baca data stok tiket dalam transaksi
        final ticketTypeSnap = await transaction.get(ticketTypeRef);

        if (!ticketTypeSnap.exists) {
          throw const TicketUnavailableException(
              'Jenis tiket tidak ditemukan.');
        }

        final data = ticketTypeSnap.data()!;
        final quota = data['quota'] as int;
        final sold = (data['sold'] as int?) ?? 0;
        final reserved = (data['reserved'] as int?) ?? 0;
        final available = quota - sold - reserved;

        // Periksa ketersediaan stok
        if (available < booking.quantity) {
          throw TicketUnavailableException(
            'Tiket tidak tersedia dalam jumlah yang diminta. '
            'Tersisa: $available tiket.',
          );
        }

        // Kunci stok tiket sementara (increment reserved)
        transaction.update(ticketTypeRef, {
          'reserved': FieldValue.increment(booking.quantity),
        });

        // Buat dokumen pemesanan baru
        final bookingRef = _firestore.collection('bookings').doc();
        final now = DateTime.now();
        final expiresAt = now.add(const Duration(minutes: 15));

        final bookingWithId = booking.copyWith(
          id: bookingRef.id,
          createdAt: now,
          expiresAt: expiresAt,
        );

        transaction.set(bookingRef, bookingWithId.toFirestore());
        createdBooking = bookingWithId;
      });

      return createdBooking;
    } on FirebaseException catch (e) {
      throw ServerException(
          e.message ?? 'Gagal membuat pemesanan.');
    } on AppException {
      rethrow;
    } catch (e) {
      throw ServerException('Terjadi kesalahan saat membuat pemesanan.');
    }
  }

  @override
  Future<void> updateBookingStatus(
      String bookingId, BookingStatus status) async {
    try {
      final Map<String, dynamic> updates = {
        'status': status.value,
        'updatedAt': Timestamp.fromDate(DateTime.now()),
      };

      // Tambahkan timestamp sesuai status
      if (status == BookingStatus.berhasil) {
        updates['paidAt'] = Timestamp.fromDate(DateTime.now());
      } else if (status == BookingStatus.dibatalkan ||
          status == BookingStatus.kadaluarsa) {
        updates['cancelledAt'] = Timestamp.fromDate(DateTime.now());
      }

      await _firestore
          .collection('bookings')
          .doc(bookingId)
          .update(updates);
    } on FirebaseException catch (e) {
      throw ServerException(
          e.message ?? 'Gagal memperbarui status pemesanan.');
    } catch (e) {
      if (e is AppException) rethrow;
      throw ServerException(
          'Terjadi kesalahan saat memperbarui status pemesanan.');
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
          .toList();

      // Sort di client untuk menghindari kebutuhan composite index Firestore
      bookings.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return bookings;
    } on FirebaseException catch (e) {
      throw ServerException(
          e.message ?? 'Gagal mengambil riwayat pemesanan.');
    } catch (e) {
      if (e is AppException) rethrow;
      throw ServerException(
          'Terjadi kesalahan saat mengambil riwayat pemesanan.');
    }
  }

  @override
  Stream<BookingModel> watchBooking(String bookingId) {
    return _firestore
        .collection('bookings')
        .doc(bookingId)
        .snapshots()
        .map((doc) {
      if (!doc.exists) {
        throw const ServerException('Pemesanan tidak ditemukan.');
      }
      return BookingModel.fromFirestore(doc);
    }).handleError((Object error) {
      if (error is FirebaseException) {
        throw ServerException(
            error.message ?? 'Gagal memantau data pemesanan.');
      }
      if (error is AppException) throw error;
      throw ServerException(
          'Terjadi kesalahan saat memantau data pemesanan.');
    });
  }

  @override
  Future<void> cancelBooking(String bookingId) async {
    try {
      await _firestore.runTransaction((transaction) async {
        final bookingRef =
            _firestore.collection('bookings').doc(bookingId);
        final bookingSnap = await transaction.get(bookingRef);

        if (!bookingSnap.exists) {
          throw const BookingCancellationException(
              'Pemesanan tidak ditemukan.');
        }

        final data = bookingSnap.data()!;
        final currentStatus = data['status'] as String;

        // Hanya pemesanan dengan status tertentu yang dapat dibatalkan
        if (currentStatus != BookingStatus.berhasil.value &&
            currentStatus != BookingStatus.menungguPembayaran.value) {
          throw BookingCancellationException(
            'Pemesanan dengan status "$currentStatus" tidak dapat dibatalkan.',
          );
        }

        final eventId = data['eventId'] as String;
        final ticketTypeId = data['ticketTypeId'] as String;
        final quantity = data['quantity'] as int;
        final now = DateTime.now();

        // Perbarui status pemesanan
        transaction.update(bookingRef, {
          'status': BookingStatus.dibatalkan.value,
          'cancelledAt': Timestamp.fromDate(now),
          'updatedAt': Timestamp.fromDate(now),
        });

        // Lepas kunci stok tiket
        final ticketTypeRef = _firestore
            .collection('events')
            .doc(eventId)
            .collection('ticketTypes')
            .doc(ticketTypeId);

        if (currentStatus == BookingStatus.menungguPembayaran.value) {
          // Kurangi reserved jika masih menunggu pembayaran
          transaction.update(ticketTypeRef, {
            'reserved': FieldValue.increment(-quantity),
          });
        } else if (currentStatus == BookingStatus.berhasil.value) {
          // Kurangi sold dan kembalikan ke kuota jika sudah berhasil
          transaction.update(ticketTypeRef, {
            'sold': FieldValue.increment(-quantity),
          });
        }
      });
    } on FirebaseException catch (e) {
      throw ServerException(e.message ?? 'Gagal membatalkan pemesanan.');
    } on AppException {
      rethrow;
    } catch (e) {
      throw ServerException(
          'Terjadi kesalahan saat membatalkan pemesanan.');
    }
  }

  @override
  Future<void> confirmDemoPayment(String bookingId) async {
    try {
      await _firestore.runTransaction((transaction) async {
        final bookingRef = _firestore.collection('bookings').doc(bookingId);
        final bookingSnap = await transaction.get(bookingRef);

        if (!bookingSnap.exists) {
          throw const ServerException('Pemesanan tidak ditemukan.');
        }

        final data = bookingSnap.data()!;
        final eventId = data['eventId'] as String;
        final ticketTypeId = data['ticketTypeId'] as String;
        final quantity = data['quantity'] as int;
        final now = DateTime.now();

        // Generate kode tiket
        final ticketCodes = List.generate(
          quantity,
          (i) => 'DEMO-${bookingId.substring(0, 8).toUpperCase()}-${(i + 1).toString().padLeft(2, '0')}',
        );

        // Update booking jadi berhasil
        transaction.update(bookingRef, {
          'status': BookingStatus.berhasil.value,
          'paidAt': Timestamp.fromDate(now),
          'ticketCodes': ticketCodes,
          'updatedAt': Timestamp.fromDate(now),
        });

        // Pindahkan reserved → sold di ticketType
        final ticketTypeRef = _firestore
            .collection('events')
            .doc(eventId)
            .collection('ticketTypes')
            .doc(ticketTypeId);

        transaction.update(ticketTypeRef, {
          'reserved': FieldValue.increment(-quantity),
          'sold': FieldValue.increment(quantity),
        });
      });
    } on FirebaseException catch (e) {
      throw ServerException(e.message ?? 'Gagal mengkonfirmasi pembayaran.');
    } on AppException {
      rethrow;
    } catch (e) {
      throw ServerException('Terjadi kesalahan saat mengkonfirmasi pembayaran.');
    }
  }
}
