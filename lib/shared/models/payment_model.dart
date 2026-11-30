import 'package:cloud_firestore/cloud_firestore.dart';

import 'firestore_parse_utils.dart';

/// Model data untuk transaksi pembayaran.
/// Koleksi Firestore: `payments/{paymentId}`
class PaymentModel {
  final String id;
  final String bookingId;
  final String userId;
  final double amount;
  final String method;
  final String midtransOrderId;
  final String? snapToken;
  final String status;
  final DateTime createdAt;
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

  bool get isSettled => status == 'settlement';
  bool get isPending => status == 'pending';
  bool get isFailed =>
      status == 'cancel' || status == 'expire' || status == 'deny';

  factory PaymentModel.fromFirestore(DocumentSnapshot doc) {
    final data = (doc.data() as Map<String, dynamic>?) ?? <String, dynamic>{};
    return PaymentModel.fromMap(data, id: doc.id);
  }

  factory PaymentModel.fromMap(Map<String, dynamic> data, {String? id}) {
    return PaymentModel(
      id: id ?? (data['id'] as String? ?? ''),
      bookingId: (data['bookingId'] as String?) ?? '',
      userId: (data['userId'] as String?) ?? '',
      amount: (data['amount'] as num?)?.toDouble() ?? 0.0,
      method: (data['method'] as String?) ?? '',
      midtransOrderId: (data['midtransOrderId'] as String?) ?? '',
      snapToken: data['snapToken'] as String?,
      status: (data['status'] as String?) ?? 'pending',
      createdAt: parseDateTime(data['createdAt']),
      settledAt: parseNullableDateTime(data['settledAt']),
    );
  }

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
      'settledAt': settledAt != null ? Timestamp.fromDate(settledAt!) : null,
    };
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'bookingId': bookingId,
      'userId': userId,
      'amount': amount,
      'method': method,
      'midtransOrderId': midtransOrderId,
      'snapToken': snapToken,
      'status': status,
      'createdAt': createdAt.toIso8601String(),
      'settledAt': settledAt?.toIso8601String(),
    };
  }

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
          id == other.id &&
          bookingId == other.bookingId &&
          userId == other.userId &&
          amount == other.amount &&
          method == other.method &&
          midtransOrderId == other.midtransOrderId &&
          snapToken == other.snapToken &&
          status == other.status &&
          createdAt == other.createdAt &&
          settledAt == other.settledAt;

  @override
  int get hashCode => Object.hash(
        id,
        bookingId,
        userId,
        amount,
        method,
        midtransOrderId,
        snapToken,
        status,
        createdAt,
        settledAt,
      );

  @override
  String toString() =>
      'PaymentModel(id: $id, bookingId: $bookingId, amount: $amount, status: $status)';
}
