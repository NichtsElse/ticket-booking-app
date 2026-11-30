import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/config/backend_mode_provider.dart';
import '../models/enums.dart';
import '../models/event_model.dart';
import '../models/ticket_model.dart';
import '../models/verification_log_model.dart';
import 'local_demo_store.dart';

sealed class VerificationResult {
  const VerificationResult();
}

class TicketValid extends VerificationResult {
  final TicketModel ticket;
  const TicketValid(this.ticket);
}

class TicketAlreadyUsed extends VerificationResult {
  final TicketModel ticket;
  const TicketAlreadyUsed(this.ticket);
}

class TicketCancelled extends VerificationResult {
  final TicketModel ticket;
  const TicketCancelled(this.ticket);
}

class TicketNotFound extends VerificationResult {
  const TicketNotFound();
}

class VerificationError extends VerificationResult {
  final String message;
  const VerificationError(this.message);
}

/// Service untuk memverifikasi keabsahan tiket saat pemindaian QR atau input manual.
class TicketVerificationService {
  final FirebaseFirestore? _firestore;
  final LocalDemoStore? _demoStore;
  final Uuid _uuid;

  TicketVerificationService({
    FirebaseFirestore? firestore,
    LocalDemoStore? demoStore,
    Uuid? uuid,
  })  : _firestore = demoStore == null
            ? (firestore ?? FirebaseFirestore.instance)
            : null,
        _demoStore = demoStore,
        _uuid = uuid ?? const Uuid();

  Future<VerificationResult> verifyTicket({
    required String ticketCode,
    required String scannerId,
    bool isAdminScanner = false,
  }) async {
    final cleaned = ticketCode.trim();
    // Cegah error Firestore path invalid apabila QR berisi URL atau string kosong
    if (cleaned.isEmpty || cleaned.contains('/')) {
      return const TicketNotFound();
    }

    if (_demoStore != null) {
      return _verifyInDemoStore(
        ticketCode: cleaned,
        scannerId: scannerId,
        isAdminScanner: isAdminScanner,
      );
    }

    final firestore = _firestore!;
    final ticketRef = firestore.collection('tickets').doc(cleaned);
    final now = DateTime.now();

    try {
      VerificationResult result = const TicketNotFound();

      await firestore.runTransaction((transaction) async {
        final ticketSnap = await transaction.get(ticketRef);
        if (!ticketSnap.exists) {
          result = const TicketNotFound();
          return;
        }

        final ticket = TicketModel.fromFirestore(ticketSnap);

        // Pastikan penyelenggara hanya memverifikasi tiket acaranya sendiri & acara belum dibatalkan
        final eventSnap = await transaction
            .get(firestore.collection('events').doc(ticket.eventId));
        if (eventSnap.exists) {
          final event = EventModel.fromFirestore(eventSnap);
          if (!isAdminScanner && event.organizerId != scannerId) {
            result = const VerificationError(
              'Tiket ini milik acara penyelenggara lain.',
            );
            return;
          }
          if (event.status == EventStatus.dibatalkan) {
            result = VerificationError(
              'Acara "${event.name}" telah dibatalkan oleh penyelenggara.',
            );
            return;
          }
        }

        if (ticket.status == TicketStatus.aktif) {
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
          result = TicketCancelled(ticket);
        }
      });

      await _writeVerificationLog(
        ticketCode: cleaned,
        scannerId: scannerId,
        result: result,
        verifiedAt: now,
      );

      return result;
    } catch (e) {
      return VerificationError(
        'Terjadi kesalahan saat memverifikasi tiket: $e',
      );
    }
  }

  VerificationResult _verifyInDemoStore({
    required String ticketCode,
    required String scannerId,
    required bool isAdminScanner,
  }) {
    final store = _demoStore!;
    final now = DateTime.now();
    final ticket = store.getTicket(ticketCode);

    VerificationResult result;
    if (ticket == null) {
      result = const TicketNotFound();
    } else {
      final event = store.getEvent(ticket.eventId);
      if (!isAdminScanner && event != null && event.organizerId != scannerId) {
        result = const VerificationError(
          'Tiket ini milik acara penyelenggara lain.',
        );
      } else if (event != null && event.status == EventStatus.dibatalkan) {
        result = VerificationError(
          'Acara "${event.name}" telah dibatalkan oleh penyelenggara.',
        );
      } else if (ticket.status == TicketStatus.aktif) {
        final updated = ticket.copyWith(
          status: TicketStatus.sudahDigunakan,
          usedAt: now,
        );
        store.upsertTicket(updated);
        result = TicketValid(updated);
      } else if (ticket.status == TicketStatus.sudahDigunakan) {
        result = TicketAlreadyUsed(ticket);
      } else {
        result = TicketCancelled(ticket);
      }
    }

    final log = _buildLog(
      ticketCode: ticketCode,
      scannerId: scannerId,
      result: result,
      verifiedAt: now,
    );
    store.addVerificationLog(log);
    return result;
  }

  VerificationLogModel _buildLog({
    required String ticketCode,
    required String scannerId,
    required VerificationResult result,
    required DateTime verifiedAt,
  }) {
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
        resultCode = 'sudah_digunakan';
      case TicketCancelled(:final ticket):
        eventId = ticket.eventId;
        resultCode = 'dibatalkan';
      case TicketNotFound():
      case VerificationError():
        resultCode = 'tidak_valid';
    }

    return VerificationLogModel(
      id: _uuid.v4(),
      ticketCode: ticketCode,
      eventId: eventId,
      scannerId: scannerId,
      isValid: isValid,
      result: resultCode,
      verifiedAt: verifiedAt,
    );
  }

  Future<void> _writeVerificationLog({
    required String ticketCode,
    required String scannerId,
    required VerificationResult result,
    required DateTime verifiedAt,
  }) async {
    final log = _buildLog(
      ticketCode: ticketCode,
      scannerId: scannerId,
      result: result,
      verifiedAt: verifiedAt,
    );

    try {
      await _firestore!
          .collection('verification_logs')
          .doc(log.id)
          .set(log.toFirestore());
    } catch (_) {
      // Log gagal tidak boleh mengganggu alur verifikasi utama
    }
  }
}

final ticketVerificationServiceProvider =
    Provider<TicketVerificationService>((ref) {
  final isDemo = ref.watch(isDemoModeProvider);
  return isDemo
      ? TicketVerificationService(demoStore: LocalDemoStore.instance)
      : TicketVerificationService();
});
