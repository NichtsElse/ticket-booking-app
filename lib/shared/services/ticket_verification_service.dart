import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uuid/uuid.dart';

import '../models/enums.dart';
import '../models/ticket_model.dart';
import '../models/verification_log_model.dart';

/// Hasil verifikasi tiket setelah memindai QR Code.
sealed class VerificationResult {
  const VerificationResult();
}

/// Tiket valid dan belum digunakan — izinkan masuk.
class TicketValid extends VerificationResult {
  final TicketModel ticket;
  const TicketValid(this.ticket);
}

/// Tiket sudah pernah digunakan sebelumnya.
class TicketAlreadyUsed extends VerificationResult {
  final TicketModel ticket;
  const TicketAlreadyUsed(this.ticket);
}

/// Kode tiket tidak dikenali di Firestore.
class TicketNotFound extends VerificationResult {
  const TicketNotFound();
}

/// Terjadi error saat memverifikasi tiket.
class VerificationError extends VerificationResult {
  final String message;
  const VerificationError(this.message);
}

/// Service untuk memverifikasi tiket di pintu masuk.
///
/// Menggunakan Firestore Transaction untuk mencegah race condition saat
/// beberapa pemindai memverifikasi tiket yang sama secara bersamaan.
///
/// Requirements: 10.2, 10.3, 10.4, 10.5, 10.6
class TicketVerificationService {
  final FirebaseFirestore _firestore;
  final Uuid _uuid;

  TicketVerificationService({
    FirebaseFirestore? firestore,
    Uuid? uuid,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _uuid = uuid ?? const Uuid();

  /// Memverifikasi tiket berdasarkan [ticketCode] yang dipindai dari QR Code.
  ///
  /// - Jika tiket `aktif`: update status ke `sudah_digunakan`, catat log, kembalikan [TicketValid].
  /// - Jika tiket `sudahDigunakan`: catat log, kembalikan [TicketAlreadyUsed].
  /// - Jika tiket tidak ditemukan: catat log, kembalikan [TicketNotFound].
  ///
  /// [scannerId] adalah UID penyelenggara yang melakukan pemindaian.
  Future<VerificationResult> verifyTicket({
    required String ticketCode,
    required String scannerId,
  }) async {
    final ticketRef = _firestore.collection('tickets').doc(ticketCode);
    final now = DateTime.now();

    try {
      VerificationResult result = const TicketNotFound();

      await _firestore.runTransaction((transaction) async {
        final ticketSnap = await transaction.get(ticketRef);

        if (!ticketSnap.exists) {
          // Tiket tidak ditemukan — tidak ada yang perlu di-update
          result = const TicketNotFound();
          return;
        }

        final ticket = TicketModel.fromFirestore(ticketSnap);

        if (ticket.status == TicketStatus.aktif) {
          // Tiket valid — update status ke sudahDigunakan
          transaction.update(ticketRef, {
            'status': TicketStatus.sudahDigunakan.value,
            'usedAt': Timestamp.fromDate(now),
          });
          result = TicketValid(
            ticket.copyWith(
              status: TicketStatus.sudahDigunakan,
              usedAt: now,
            ),
          );
        } else if (ticket.status == TicketStatus.sudahDigunakan) {
          result = TicketAlreadyUsed(ticket);
        } else {
          // Status dibatalkan — perlakukan sebagai tidak valid
          result = const TicketNotFound();
        }
      });

      // Catat log verifikasi setelah transaksi selesai
      await _writeVerificationLog(
        ticketCode: ticketCode,
        scannerId: scannerId,
        result: result,
        verifiedAt: now,
      );

      return result;
    } catch (e) {
      return VerificationError(
        'Terjadi kesalahan saat memverifikasi tiket: ${e.toString()}',
      );
    }
  }

  /// Menulis log verifikasi ke koleksi `verification_logs` di Firestore.
  Future<void> _writeVerificationLog({
    required String ticketCode,
    required String scannerId,
    required VerificationResult result,
    required DateTime verifiedAt,
  }) async {
    final logId = _uuid.v4();
    String eventId = '';
    bool isValid = false;
    String resultCode = 'tidak_valid';

    switch (result) {
      case TicketValid(:final ticket):
        eventId = ticket.eventId;
        isValid = true;
        resultCode = 'valid';
      case TicketAlreadyUsed(:final ticket):
        eventId = ticket.eventId;
        isValid = false;
        resultCode = 'sudah_digunakan';
      case TicketNotFound():
        isValid = false;
        resultCode = 'tidak_valid';
      case VerificationError():
        isValid = false;
        resultCode = 'tidak_valid';
    }

    final log = VerificationLogModel(
      id: logId,
      ticketCode: ticketCode,
      eventId: eventId,
      scannerId: scannerId,
      isValid: isValid,
      result: resultCode,
      verifiedAt: verifiedAt,
    );

    try {
      await _firestore
          .collection('verification_logs')
          .doc(logId)
          .set(log.toFirestore());
    } catch (_) {
      // Log gagal tidak boleh mengganggu alur verifikasi utama
    }
  }
}
