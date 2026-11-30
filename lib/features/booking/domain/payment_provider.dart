import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/exceptions/app_exception.dart';
import '../../../features/auth/domain/auth_provider.dart';
import '../../../shared/models/booking_model.dart';
import 'booking_provider.dart';

export 'booking_provider.dart' show watchBookingProvider;

enum PaymentMethodGroup { qris, virtualAccount, eWallet }

class PaymentMethodOption {
  final String id;
  final String label;
  final String subtitle;
  final PaymentMethodGroup group;
  final String? vaPrefix;

  const PaymentMethodOption({
    required this.id,
    required this.label,
    required this.subtitle,
    required this.group,
    this.vaPrefix,
  });

  String buildVirtualAccount(String bookingId) {
    final numericHash = bookingId.codeUnits
        .fold<int>(0, (acc, c) => (acc * 31 + c) % 100000000)
        .toString()
        .padLeft(8, '0');
    return '${vaPrefix ?? '8800'}$numericHash';
  }
}

const List<PaymentMethodOption> kFreePaymentMethods = [
  PaymentMethodOption(
    id: 'QRIS',
    label: 'QRIS Instan',
    subtitle: 'Scan dari aplikasi bank atau e-wallet mana saja',
    group: PaymentMethodGroup.qris,
  ),
  PaymentMethodOption(
    id: 'BCA Virtual Account',
    label: 'BCA Virtual Account',
    subtitle: 'Verifikasi otomatis tanpa biaya admin tambahan',
    group: PaymentMethodGroup.virtualAccount,
    vaPrefix: '390108',
  ),
  PaymentMethodOption(
    id: 'Mandiri Virtual Account',
    label: 'Mandiri Virtual Account',
    subtitle: 'Bayar melalui Livin\' by Mandiri atau ATM',
    group: PaymentMethodGroup.virtualAccount,
    vaPrefix: '895080',
  ),
  PaymentMethodOption(
    id: 'BNI Virtual Account',
    label: 'BNI Virtual Account',
    subtitle: 'Bayar melalui BNI Mobile Banking',
    group: PaymentMethodGroup.virtualAccount,
    vaPrefix: '880812',
  ),
  PaymentMethodOption(
    id: 'BRI Virtual Account',
    label: 'BRI Virtual Account (BRIVA)',
    subtitle: 'Bayar melalui BRImo atau ATM BRI',
    group: PaymentMethodGroup.virtualAccount,
    vaPrefix: '128088',
  ),
  PaymentMethodOption(
    id: 'GoPay',
    label: 'GoPay',
    subtitle: 'Pembayaran instan via aplikasi Gojek',
    group: PaymentMethodGroup.eWallet,
  ),
  PaymentMethodOption(
    id: 'OVO',
    label: 'OVO',
    subtitle: 'Konfirmasi cepat dengan OVO Cash',
    group: PaymentMethodGroup.eWallet,
  ),
  PaymentMethodOption(
    id: 'DANA',
    label: 'DANA',
    subtitle: 'Dompet digital DANA',
    group: PaymentMethodGroup.eWallet,
  ),
  PaymentMethodOption(
    id: 'ShopeePay',
    label: 'ShopeePay',
    subtitle: 'Bayar langsung via ShopeePay',
    group: PaymentMethodGroup.eWallet,
  ),
];

class PaymentActionState {
  final bool isProcessing;
  final String? errorMessage;

  const PaymentActionState({
    this.isProcessing = false,
    this.errorMessage,
  });
}

class PaymentActionNotifier extends StateNotifier<PaymentActionState> {
  final Ref _ref;

  PaymentActionNotifier(this._ref) : super(const PaymentActionState());

  Future<BookingModel?> confirmPayment(
    String bookingId, {
    required String paymentMethod,
    List<String>? batchIds,
  }) async {
    state = const PaymentActionState(isProcessing: true);
    try {
      final repo = _ref.read(bookingRepositoryProvider);
      final ids = (batchIds != null && batchIds.isNotEmpty)
          ? batchIds
          : [bookingId];
      BookingModel? firstUpdated;
      for (final id in ids) {
        final updated = await repo.confirmPayment(
          id,
          paymentMethod: paymentMethod,
        );
        firstUpdated ??= updated;
      }
      final user = _ref.read(authStateProvider).valueOrNull;
      if (user != null) {
        _ref.invalidate(userBookingsProvider(user.id));
      }
      state = const PaymentActionState(isProcessing: false);
      return firstUpdated;
    } catch (e) {
      state = PaymentActionState(
        isProcessing: false,
        errorMessage: AppException.extractMessage(e),
      );
      return null;
    }
  }
}

final paymentActionProvider = StateNotifierProvider.autoDispose<
    PaymentActionNotifier, PaymentActionState>(
  (ref) => PaymentActionNotifier(ref),
);
