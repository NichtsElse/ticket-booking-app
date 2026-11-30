import '../../../shared/models/booking_model.dart';
import '../../../shared/models/enums.dart';
import '../../../shared/models/ticket_model.dart';

/// Interface abstrak untuk operasi data pemesanan tiket.
abstract class BookingRepository {
  Future<BookingModel> createBooking(BookingModel booking);

  Future<void> updateBookingStatus(String bookingId, BookingStatus status);

  Future<List<BookingModel>> getUserBookings(String userId);

  Future<List<BookingModel>> getEventBookings(String eventId);

  Future<List<TicketModel>> getBookingTickets(String bookingId);

  Stream<BookingModel> watchBooking(String bookingId);

  Future<void> cancelBooking(String bookingId);

  /// Mengonfirmasi pembayaran (Virtual Gateway Gratis / Spark Transaction),
  /// memindahkan stok `reserved` -> `sold`, dan menerbitkan dokumen tiket UUID.
  Future<BookingModel> confirmPayment(
    String bookingId, {
    String paymentMethod = 'QRIS',
  });

  Future<void> confirmDemoPayment(String bookingId) =>
      confirmPayment(bookingId, paymentMethod: 'QRIS');
}
