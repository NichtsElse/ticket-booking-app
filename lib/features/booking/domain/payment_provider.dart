import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../features/auth/domain/auth_provider.dart';
import '../../../shared/models/booking_model.dart';

// Re-export watchBookingProvider for convenience
export 'checkout_provider.dart' show watchBookingProvider;

// ---------------------------------------------------------------------------
// Snap token result
// ---------------------------------------------------------------------------

/// Hasil dari Cloud Function `createMidtransTransaction`.
class MidtransSnapResult {
  final String snapToken;
  final String redirectUrl;

  const MidtransSnapResult({
    required this.snapToken,
    required this.redirectUrl,
  });
}

// ---------------------------------------------------------------------------
// Payment state
// ---------------------------------------------------------------------------

/// Status pembayaran yang terdeteksi dari URL WebView Midtrans.
enum PaymentStatus {
  /// Menunggu pengguna menyelesaikan pembayaran
  menunggu,

  /// Pembayaran berhasil (settlement)
  berhasil,

  /// Pembayaran tertunda (pending — menunggu konfirmasi bank)
  tertunda,

  /// Pembayaran gagal, dibatalkan, atau kadaluarsa
  gagal,
}

// ---------------------------------------------------------------------------
// createMidtransSnapToken provider
// ---------------------------------------------------------------------------

/// FutureProvider.family yang memanggil Cloud Function `createMidtransTransaction`
/// dan mengembalikan [MidtransSnapResult] berisi `snap_token` dan `redirect_url`.
///
/// Parameter: [BookingModel] — data booking yang akan dibayar.
///
/// Requirements: 6.1, 6.2, 6.7
final createMidtransSnapTokenProvider =
    FutureProvider.autoDispose.family<MidtransSnapResult, BookingModel>(
  (ref, booking) async {
    // Pastikan pengguna sudah login
    final authState = ref.watch(authStateProvider);
    final user = authState.valueOrNull;
    if (user == null) {
      throw Exception('Anda harus masuk untuk melanjutkan pembayaran.');
    }

    // Panggil Cloud Function
    final callable = FirebaseFunctions.instance
        .httpsCallable('createMidtransTransaction');

    final result = await callable.call<Map<String, dynamic>>({
      'bookingId': booking.id,
      'amount': booking.totalAmount,
      'customerName': booking.ordererName,
      'customerEmail': booking.ordererEmail,
      'customerPhone': booking.ordererPhone,
    });

    final data = result.data;
    final snapToken = data['snap_token'] as String?;
    final redirectUrl = data['redirect_url'] as String?;

    if (snapToken == null || snapToken.isEmpty) {
      throw Exception('Gagal mendapatkan token pembayaran dari server.');
    }

    return MidtransSnapResult(
      snapToken: snapToken,
      redirectUrl: redirectUrl ?? '',
    );
  },
);

// ---------------------------------------------------------------------------
// watchBookingProvider is re-exported at the top of this file
// ---------------------------------------------------------------------------
