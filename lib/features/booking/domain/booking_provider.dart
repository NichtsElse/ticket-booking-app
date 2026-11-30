import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/config/backend_mode_provider.dart';
import '../../../shared/models/booking_model.dart';
import '../../../shared/models/ticket_model.dart';
import '../data/demo_booking_repository.dart';
import '../data/firestore_booking_repository.dart';
import 'booking_repository.dart';

part 'booking_provider.g.dart';

@riverpod
BookingRepository bookingRepository(BookingRepositoryRef ref) {
  final isDemo = ref.watch(isDemoModeProvider);
  return isDemo ? DemoBookingRepository() : FirestoreBookingRepository();
}

@riverpod
Future<List<BookingModel>> userBookings(
  UserBookingsRef ref,
  String userId,
) async {
  final repository = ref.watch(bookingRepositoryProvider);
  return repository.getUserBookings(userId);
}

@riverpod
Future<List<BookingModel>> eventBookings(
  EventBookingsRef ref,
  String eventId,
) async {
  final repository = ref.watch(bookingRepositoryProvider);
  return repository.getEventBookings(eventId);
}

@riverpod
Future<List<TicketModel>> bookingTickets(
  BookingTicketsRef ref,
  String bookingId,
) async {
  final repository = ref.watch(bookingRepositoryProvider);
  return repository.getBookingTickets(bookingId);
}

@riverpod
Stream<BookingModel> watchBooking(
  WatchBookingRef ref,
  String bookingId,
) {
  final repository = ref.watch(bookingRepositoryProvider);
  return repository.watchBooking(bookingId);
}
