import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/exceptions/app_exception.dart';
import '../../../features/auth/domain/auth_provider.dart';
import '../../../shared/models/booking_model.dart';
import '../../../shared/models/enums.dart';
import 'booking_provider.dart';
import 'cart_item.dart';
import 'cart_provider.dart';

export 'booking_provider.dart' show watchBookingProvider;

/// State untuk proses checkout.
class CheckoutState {
  final bool isLoading;
  final String? errorMessage;
  final BookingModel? createdBooking;
  final List<BookingModel> createdBookings;

  const CheckoutState({
    this.isLoading = false,
    this.errorMessage,
    this.createdBooking,
    this.createdBookings = const [],
  });

  CheckoutState copyWith({
    bool? isLoading,
    String? errorMessage,
    BookingModel? createdBooking,
    List<BookingModel>? createdBookings,
    bool clearError = false,
    bool clearBooking = false,
  }) {
    return CheckoutState(
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      createdBooking:
          clearBooking ? null : (createdBooking ?? this.createdBooking),
      createdBookings:
          clearBooking ? const [] : (createdBookings ?? this.createdBookings),
    );
  }
}

/// StateNotifier yang mengelola alur checkout untuk satu maupun banyak item keranjang.
class CheckoutNotifier extends StateNotifier<CheckoutState> {
  final Ref _ref;

  CheckoutNotifier(this._ref) : super(const CheckoutState());

  /// Biaya layanan = 2.5% dari subtotal (min Rp 2.500, maks Rp 50.000).
  /// Tiket gratis (`subtotal <= 0`) tidak dikenakan biaya layanan (`Rp 0`).
  static double hitungBiayaLayanan(double subtotal) {
    if (subtotal <= 0) return 0.0;
    const double persentase = 0.025;
    const double minimum = 2500.0;
    const double maksimum = 50000.0;
    final fee = subtotal * persentase;
    return fee.clamp(minimum, maksimum);
  }

  Future<BookingModel?> buatBooking({
    required String ordererName,
    required String ordererEmail,
    required String ordererPhone,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);

    try {
      final authState = _ref.read(authStateProvider);
      final user = authState.valueOrNull;
      if (user == null) {
        state = state.copyWith(
          isLoading: false,
          errorMessage: 'Anda harus masuk untuk melanjutkan checkout.',
        );
        return null;
      }

      final cartState = _ref.read(cartProvider);
      if (cartState.isEmpty) {
        state = state.copyWith(
          isLoading: false,
          errorMessage: 'Keranjang kosong. Silakan pilih tiket terlebih dahulu.',
        );
        return null;
      }

      final items = List<CartItem>.from(cartState.items);
      final repository = _ref.read(bookingRepositoryProvider);
      final cartNotifier = _ref.read(cartProvider.notifier);
      final createdList = <BookingModel>[];

      for (final item in items) {
        final subtotal = item.subtotal;
        final serviceFee = hitungBiayaLayanan(subtotal);
        final totalAmount = subtotal + serviceFee;
        final now = DateTime.now();

        final booking = BookingModel(
          id: '',
          userId: user.id,
          eventId: item.eventId,
          eventName: item.eventName,
          eventDate: item.eventDate,
          eventLocation: item.eventLocation,
          eventBannerUrl: item.eventBannerUrl,
          ticketTypeId: item.ticketTypeId,
          ticketTypeName: item.ticketTypeName,
          quantity: item.quantity,
          pricePerTicket: item.price,
          serviceFee: serviceFee,
          totalAmount: totalAmount,
          status: totalAmount <= 0
              ? BookingStatus.berhasil
              : BookingStatus.menungguPembayaran,
          seatNumbers: item.seatNumbers,
          ordererName: ordererName.trim(),
          ordererEmail: ordererEmail.trim(),
          ordererPhone: ordererPhone.trim(),
          createdAt: now,
          expiresAt:
              totalAmount <= 0 ? null : now.add(const Duration(minutes: 15)),
        );

        final created = await repository.createBooking(booking);
        createdList.add(created);
        // Hapus item yang sudah berhasil di-checkout agar item lain aman
        cartNotifier.removeItem(item.eventId, item.ticketTypeId);
      }

      _ref.invalidate(userBookingsProvider(user.id));

      final primary = createdList.firstWhere(
        (b) => b.status == BookingStatus.menungguPembayaran,
        orElse: () => createdList.first,
      );

      state = state.copyWith(
        isLoading: false,
        createdBooking: primary,
        createdBookings: createdList,
      );

      return primary;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: AppException.extractMessage(e),
      );
      return null;
    }
  }

  void reset() {
    state = const CheckoutState();
  }

  void clearError() {
    state = state.copyWith(clearError: true);
  }
}

final checkoutProvider =
    StateNotifierProvider.autoDispose<CheckoutNotifier, CheckoutState>(
  (ref) => CheckoutNotifier(ref),
);
