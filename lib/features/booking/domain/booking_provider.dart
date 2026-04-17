import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../shared/models/booking_model.dart';
import '../data/firestore_booking_repository.dart';
import 'booking_repository.dart';

part 'booking_provider.g.dart';

// ---------------------------------------------------------------------------
// Repository provider
// ---------------------------------------------------------------------------

/// Menyediakan instance [FirestoreBookingRepository].
@riverpod
BookingRepository bookingRepository(BookingRepositoryRef ref) {
  return FirestoreBookingRepository();
}

// ---------------------------------------------------------------------------
// User bookings provider
// ---------------------------------------------------------------------------

/// FutureProvider untuk mengambil semua riwayat pemesanan milik pengguna.
///
/// Diurutkan berdasarkan `createdAt` secara descending (terbaru di atas).
/// Digunakan oleh tab "Riwayat Pemesanan" di [ProfilePage].
///
/// Requirements: 2.6
@riverpod
Future<List<BookingModel>> userBookings(
  UserBookingsRef ref,
  String userId,
) async {
  final repository = ref.watch(bookingRepositoryProvider);
  return repository.getUserBookings(userId);
}

// ---------------------------------------------------------------------------
// Watch booking provider (real-time stream)
// ---------------------------------------------------------------------------

/// StreamProvider untuk memantau perubahan status pemesanan secara real-time.
///
/// Digunakan oleh [TicketDetailPage] untuk menampilkan status terkini.
///
/// Requirements: 7.1, 7.2
@riverpod
Stream<BookingModel> watchBooking(
  WatchBookingRef ref,
  String bookingId,
) {
  final repository = ref.watch(bookingRepositoryProvider);
  return repository.watchBooking(bookingId);
}
