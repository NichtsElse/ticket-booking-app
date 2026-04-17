import 'package:cloud_firestore/cloud_firestore.dart';

/// Model data untuk log verifikasi tiket di pintu masuk.
/// Koleksi Firestore: `verification_logs/{logId}`
///
/// Setiap kali penyelenggara memindai QR Code tiket, satu log dibuat
/// terlepas dari apakah tiket valid, sudah digunakan, atau tidak dikenali.
class VerificationLogModel {
  /// ID dokumen Firestore (auto-generated)
  final String id;

  /// Kode tiket yang dipindai (UUID v4)
  final String ticketCode;

  /// ID acara yang terkait dengan tiket; kosong jika tiket tidak dikenali
  final String eventId;

  /// UID penyelenggara yang melakukan pemindaian
  final String scannerId;

  /// `true` jika tiket valid dan diizinkan masuk
  final bool isValid;

  /// Hasil verifikasi: `valid` | `sudah_digunakan` | `tidak_valid`
  final String result;

  /// Waktu verifikasi dilakukan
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

  /// Membuat [VerificationLogModel] dari dokumen Firestore.
  factory VerificationLogModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return VerificationLogModel(
      id: doc.id,
      ticketCode: data['ticketCode'] as String? ?? '',
      eventId: data['eventId'] as String? ?? '',
      scannerId: data['scannerId'] as String? ?? '',
      isValid: data['isValid'] as bool? ?? false,
      result: data['result'] as String? ?? 'tidak_valid',
      verifiedAt: data['verifiedAt'] != null
          ? (data['verifiedAt'] as Timestamp).toDate()
          : DateTime.now(),
    );
  }

  /// Mengonversi model ke Map untuk disimpan ke Firestore.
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

  @override
  String toString() =>
      'VerificationLogModel(id: $id, ticketCode: $ticketCode, result: $result)';
}
