import 'package:cloud_firestore/cloud_firestore.dart';

import 'firestore_parse_utils.dart';

/// Model data untuk log verifikasi tiket di pintu masuk.
/// Koleksi Firestore: `verification_logs/{logId}`
class VerificationLogModel {
  final String id;
  final String ticketCode;
  final String eventId;
  final String scannerId;
  final bool isValid;
  final String result;
  final DateTime verifiedAt;

  const VerificationLogModel({
    required this.id,
    required this.ticketCode,
    required this.eventId,
    required this.scannerId,
    required this.isValid,
    required this.result,
    required this.verifiedAt,
  });

  factory VerificationLogModel.fromFirestore(DocumentSnapshot doc) {
    final data = (doc.data() as Map<String, dynamic>?) ?? <String, dynamic>{};
    return VerificationLogModel.fromMap(data, id: doc.id);
  }

  factory VerificationLogModel.fromMap(Map<String, dynamic> data, {String? id}) {
    return VerificationLogModel(
      id: id ?? (data['id'] as String? ?? ''),
      ticketCode: (data['ticketCode'] as String?) ?? '',
      eventId: (data['eventId'] as String?) ?? '',
      scannerId: (data['scannerId'] as String?) ?? '',
      isValid: (data['isValid'] as bool?) ?? false,
      result: (data['result'] as String?) ?? 'tidak_valid',
      verifiedAt: parseDateTime(data['verifiedAt']),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'ticketCode': ticketCode,
      'eventId': eventId,
      'scannerId': scannerId,
      'isValid': isValid,
      'result': result,
      'verifiedAt': Timestamp.fromDate(verifiedAt),
    };
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'ticketCode': ticketCode,
      'eventId': eventId,
      'scannerId': scannerId,
      'isValid': isValid,
      'result': result,
      'verifiedAt': verifiedAt.toIso8601String(),
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is VerificationLogModel &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          ticketCode == other.ticketCode &&
          eventId == other.eventId &&
          scannerId == other.scannerId &&
          isValid == other.isValid &&
          result == other.result &&
          verifiedAt == other.verifiedAt;

  @override
  int get hashCode => Object.hash(
        id,
        ticketCode,
        eventId,
        scannerId,
        isValid,
        result,
        verifiedAt,
      );

  @override
  String toString() =>
      'VerificationLogModel(id: $id, ticketCode: $ticketCode, result: $result)';
}
