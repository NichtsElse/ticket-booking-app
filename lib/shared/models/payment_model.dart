import 'package:cloud_firestore/cloud_firestore.dart';

/// Model data untuk transaksi pembayaran.
/// Koleksi Firestore: `payments/{paymentId}`
class PaymentModel {
  final String id;
  final String bookingId;
  final String userId;
  final double amount;

  /// Metode pembayaran: virtual_account | gopay | ovo | dana | credit_card
  final String method;

  /// Order ID yang dikirim ke Midtrans
  final String midtransOrderId;

  /// Snap token dari Midtrans (opsional, diisi saat transaksi dibuat)
  final String? snapToken;

  /// Status pembayaran dari Midtrans: pending | settlement | cancel | expire | deny
  final String status;

  final DateTime createdAt;

  /// Waktu pembayaran berhasil dikonfirmasi; null jika belum settlement
  final DateTime? settledAt;

  const PaymentModel({
    required this.id,
    required this.bookingId,
    required this.userId,
    required this.amount,
    required this.method,
    required this.midtransOrderId,
    this.snapToken,
    required this.status,
    required this.createdAt,
    this.settledAt,
  });

  /// Apakah pembayaran sudah berhasil (settlement)
  bool get isSettled => status == 'settlement';

  /// Apakah pembayaran masih menunggu
  bool get isPending => status == 'pending';

  /// Apakah pembayaran gagal (cancel | expire | deny)
  bool get isFailed =>
      status == 'cancel' || status == 'expire' || status == 'deny';

  /// Membuat [PaymentModel] dari dokumen Firestore.
  factory PaymentModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return PaymentModel(
      id: doc.id,
      bookingId: data['bookingId'] as String,
      userId: data['userId'] as String,
      amount: (data['amount'] as num).toDouble(),
      method: data['method'] as String,
      midtransOrderId: data['midtransOrderId'] as String,
      snapToken: data['snapToken'] as String?,
      status: data['status'] as String? ?? 'pending',
      createdAt: (data['createdAt'] as Timestamp).toDate(),
      settledAt: data['settledAt'] != null
          ? (data['settledAt'] as Timestamp).toDate()
          : null,
    );
  }

  /// Mengonversi model ke Map untuk disimpan ke Firestore.
  Map<String, dynamic> toFirestore() {
    return {
      'bookingId': bookingId,
      'userId': userId,
      'amount': amount,
      'method': method,
      'midtransOrderId': midtransOrderId,
      'snapToken': snapToken,
      'status': status,
      'createdAt': Timestamp.fromDate(createdAt),
      'settledAt':
          settledAt != null ? Timestamp.fromDate(settledAt!) : null,
    };
  }

  /// Membuat salinan model dengan nilai yang diperbarui.
  PaymentModel copyWith({
    String? id,
    String? bookingId,
    String? userId,
    double? amount,
    String? method,
    String? midtransOrderId,
    String? snapToken,
    String? status,
    DateTime? createdAt,
    DateTime? settledAt,
    bool clearSnapToken = false,
    bool clearSettledAt = false,
  }) {
    return PaymentModel(
      id: id ?? this.id,
      bookingId: bookingId ?? this.bookingId,
      userId: userId ?? this.userId,
      amount: amount ?? this.amount,
      method: method ?? this.method,
      midtransOrderId: midtransOrderId ?? this.midtransOrderId,
      snapToken: clearSnapToken ? null : (snapToken ?? this.snapToken),
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      settledAt: clearSettledAt ? null : (settledAt ?? this.settledAt),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PaymentModel &&
          runtimeType == other.runtimeType &&
          id == other.id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() =>
      'PaymentModel(id: $id, bookingId: $bookingId, amount: $amount, status: $status)';
}
