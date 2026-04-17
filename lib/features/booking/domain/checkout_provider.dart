import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../features/auth/domain/auth_provider.dart';
import '../../../shared/models/booking_model.dart';
import '../../../shared/models/enums.dart';
import '../domain/cart_provider.dart';
import 'booking_provider.dart';

// ---------------------------------------------------------------------------
// Checkout state
// ---------------------------------------------------------------------------

/// State untuk proses checkout.
///
/// Requirements: 5.5, 5.6, 5.7, 5.8
class CheckoutState {
  /// Apakah sedang memproses pembuatan booking.
  final bool isLoading;

  /// Pesan error, null jika tidak ada.
  final String? errorMessage;

  /// Booking yang berhasil dibuat (setelah konfirmasi checkout).
  final BookingModel? createdBooking;

  const CheckoutState({
    this.isLoading = false,
    this.errorMessage,
    this.createdBooking,
  });

  CheckoutState copyWith({
    bool? isLoading,
    String? errorMessage,
    BookingModel? createdBooking,
    bool clearError = false,
    bool clearBooking = false,
  }) {
    return CheckoutState(
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      createdBooking:
          clearBooking ? null : (createdBooking ?? this.createdBooking),
    );
  }
}

// ---------------------------------------------------------------------------
// Checkout notifier
// ---------------------------------------------------------------------------

/// StateNotifier yang mengelola alur checkout:
/// - Membuat dokumen booking di Firestore (dengan Firestore Transaction)
/// - Mengunci stok tiket sementara (increment `reserved`)
/// - Menyimpan timestamp kadaluarsa 15 menit
/// - Mengosongkan keranjang setelah booking berhasil dibuat
///
/// Requirements: 5.5, 5.6, 5.7, 5.8
class CheckoutNotifier extends StateNotifier<CheckoutState> {
  final Ref _ref;

  CheckoutNotifier(this._ref) : super(const CheckoutState());

  /// Menghitung biaya layanan dari subtotal.
  ///
  /// Biaya layanan = 2.5% dari subtotal, minimum Rp 2.500, maksimum Rp 50.000.
  static double hitungBiayaLayanan(double subtotal) {
    const double persentase = 0.025;
    const double minimum = 2500.0;
    const double maksimum = 50000.0;
    final fee = subtotal * persentase;
    return fee.clamp(minimum, maksimum);
  }

  /// Memulai proses checkout dari item keranjang.
  ///
  /// Membuat satu booking per item keranjang (saat ini hanya mendukung
  /// satu item — item pertama dalam keranjang).
  ///
  /// Mengembalikan [BookingModel] yang berhasil dibuat, atau null jika gagal.
  ///
  /// Requirements: 5.5, 5.6, 5.7
  Future<BookingModel?> buatBooking({
    required String ordererName,
    required String ordererEmail,
    required String ordererPhone,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);

    try {
      // Ambil user yang sedang login
      final authState = _ref.read(authStateProvider);
      final user = authState.valueOrNull;
      if (user == null) {
        state = state.copyWith(
          isLoading: false,
          errorMessage: 'Anda harus masuk untuk melanjutkan checkout.',
        );
        return null;
      }

      // Ambil item keranjang
      final cartState = _ref.read(cartProvider);
      if (cartState.isEmpty) {
        state = state.copyWith(
          isLoading: false,
          errorMessage: 'Keranjang kosong. Silakan pilih tiket terlebih dahulu.',
        );
        return null;
      }

      // Gunakan item pertama (satu booking per checkout)
      final item = cartState.items.first;
      final subtotal = item.subtotal;
      final serviceFee = hitungBiayaLayanan(subtotal);
      final totalAmount = subtotal + serviceFee;

      final now = DateTime.now();
      final expiresAt = now.add(const Duration(minutes: 15));

      // Buat model booking (id akan diisi oleh repository)
      final booking = BookingModel(
        id: '',
        userId: user.id,
        eventId: item.eventId,
        eventName: item.eventName,
        ticketTypeId: item.ticketTypeId,
        ticketTypeName: item.ticketTypeName,
        quantity: item.quantity,
        pricePerTicket: item.price,
        serviceFee: serviceFee,
        totalAmount: totalAmount,
        status: BookingStatus.menungguPembayaran,
        ordererName: ordererName,
        ordererEmail: ordererEmail,
        ordererPhone: ordererPhone,
        createdAt: now,
        expiresAt: expiresAt,
      );

      // Simpan ke Firestore (transaction: increment reserved + create booking)
      final repository = _ref.read(bookingRepositoryProvider);
      final createdBooking = await repository.createBooking(booking);

      // Kosongkan keranjang setelah booking berhasil
      _ref.read(cartProvider.notifier).clearCart();

      state = state.copyWith(
        isLoading: false,
        createdBooking: createdBooking,
      );

      return createdBooking;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.toString().replaceFirst('Exception: ', ''),
      );
      return null;
    }
  }

  /// Mereset state checkout.
  void reset() {
    state = const CheckoutState();
  }

  /// Menghapus pesan error.
  void clearError() {
    state = state.copyWith(clearError: true);
  }
}

// ---------------------------------------------------------------------------
// Providers
// ---------------------------------------------------------------------------

/// Provider untuk [CheckoutNotifier].
///
/// Requirements: 5.5, 5.6, 5.7, 5.8
final checkoutProvider =
    StateNotifierProvider.autoDispose<CheckoutNotifier, CheckoutState>(
  (ref) => CheckoutNotifier(ref),
);

/// StreamProvider.family untuk memantau booking secara real-time.
///
/// Digunakan oleh [CheckoutPage] untuk mendapatkan update status booking
/// dan mendeteksi kadaluarsa.
///
/// Requirements: 5.8
final watchBookingProvider =
    StreamProvider.autoDispose.family<BookingModel, String>(
  (ref, bookingId) {
    final repository = ref.watch(bookingRepositoryProvider);
    return repository.watchBooking(bookingId);
  },
);
