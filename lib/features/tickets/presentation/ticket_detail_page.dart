import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../../../features/booking/domain/booking_provider.dart';
import '../../../features/events/domain/event_provider.dart';
import '../../../shared/models/booking_model.dart';
import '../../../shared/models/enums.dart';
import '../../../shared/models/event_model.dart';
import '../../../shared/services/ticket_cache_service.dart';
import '../../../shared/services/ticket_pdf_service.dart';

/// Halaman detail tiket — menampilkan informasi lengkap pemesanan beserta
/// QR Code untuk setiap kode tiket.
///
/// Requirements: 7.1, 7.2, 7.3, 7.4, 7.5
class TicketDetailPage extends ConsumerWidget {
  const TicketDetailPage({super.key, required this.bookingId});

  final String bookingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bookingAsync = ref.watch(watchBookingProvider(bookingId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail Tiket'),
      ),
      body: bookingAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline, size: 48, color: Colors.red),
                const SizedBox(height: 12),
                Text(
                  'Gagal memuat detail tiket.',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  error.toString(),
                  style: Theme.of(context).textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
        data: (booking) {
          final eventAsync = ref.watch(eventDetailProvider(booking.eventId));
          final event = eventAsync.valueOrNull;
          return _TicketDetailContent(booking: booking, event: event);
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Main content
// ---------------------------------------------------------------------------

class _TicketDetailContent extends ConsumerStatefulWidget {
  const _TicketDetailContent({required this.booking, this.event});

  final BookingModel booking;
  final EventModel? event;

  @override
  ConsumerState<_TicketDetailContent> createState() =>
      _TicketDetailContentState();
}

class _TicketDetailContentState extends ConsumerState<_TicketDetailContent> {
  bool _isGeneratingPdf = false;
  bool _isCancelling = false;

  @override
  void initState() {
    super.initState();
    _autoSaveToCache();
  }

  /// Simpan tiket aktif ke Hive secara otomatis saat halaman dibuka.
  /// Requirements: 7.3, 12.2
  Future<void> _autoSaveToCache() async {
    final booking = widget.booking;
    if (booking.status == BookingStatus.berhasil &&
        booking.ticketCodes.isNotEmpty) {
      try {
        await TicketCacheService().saveTicket(booking);
      } catch (_) {
        // Gagal menyimpan cache tidak boleh mengganggu tampilan
      }
    }
  }

  /// Membuat PDF dan mengembalikan [File], atau null jika gagal.
  Future<File?> _buildPdf() async {
    setState(() => _isGeneratingPdf = true);
    try {
      return await TicketPdfService().generateTicketPdf(widget.booking);
    } finally {
      if (mounted) setState(() => _isGeneratingPdf = false);
    }
  }

  /// Unduh tiket: buat PDF lalu buka via share sheet (simpan/buka).
  /// Requirements: 7.4
  Future<void> _downloadTicket() async {
    try {
      final file = await _buildPdf();
      if (file == null || !mounted) return;
      await Share.shareXFiles(
        [XFile(file.path, mimeType: 'application/pdf')],
        subject: 'Tiket - ${widget.booking.eventName}',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal membuat PDF: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  /// Bagikan tiket: buat PDF lalu buka dialog berbagi.
  /// Requirements: 7.5
  Future<void> _shareTicket() async {
    try {
      final file = await _buildPdf();
      if (file == null || !mounted) return;
      await Share.shareXFiles(
        [XFile(file.path, mimeType: 'application/pdf')],
        subject: 'Tiket - ${widget.booking.eventName}',
        text:
            'Tiket saya untuk acara ${widget.booking.eventName}. '
            'Tunjukkan kode QR saat memasuki acara.',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal membuat PDF: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  /// Tampilkan dialog konfirmasi pembatalan, lalu batalkan pemesanan jika
  /// pengguna mengonfirmasi.
  ///
  /// Menampilkan peringatan 24 jam hanya jika acara berlangsung dalam
  /// kurang dari 24 jam ke depan (Requirements: 7.8).
  ///
  /// Requirements: 7.6, 7.7, 7.8
  Future<void> _cancelBooking(BuildContext context) async {
    final event = widget.event;
    final now = DateTime.now();
    final isWithin24Hours = event != null &&
        event.startDate.difference(now).inHours < 24 &&
        event.startDate.isAfter(now);

    final String dialogContent = isWithin24Hours
        ? 'Pembatalan kurang dari 24 jam sebelum acara tidak dapat '
            'dikembalikan dananya.\n\n'
            'Apakah Anda yakin ingin membatalkan pemesanan ini?'
        : 'Apakah Anda yakin ingin membatalkan pemesanan ini?';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Batalkan Pemesanan?'),
        content: Text(dialogContent),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Ya, Batalkan'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isCancelling = true);
    try {
      final repository = ref.read(bookingRepositoryProvider);
      await repository.cancelBooking(widget.booking.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pemesanan berhasil dibatalkan.'),
        ),
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _isCancelling = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final booking = widget.booking;
    final event = widget.event;
    final theme = Theme.of(context);
    final dateFormatter = DateFormat('dd MMMM yyyy, HH:mm', 'id_ID');
    final currencyFormatter = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );

    return Stack(
      children: [
        Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // ── Status badge ────────────────────────────────────
                    Center(child: _StatusBadge(status: booking.status)),
                    const SizedBox(height: 20),

                    // ── Event info card ─────────────────────────────────
                    _SectionCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            booking.eventName,
                            style: theme.textTheme.headlineSmall,
                          ),
                          const SizedBox(height: 12),
                          // Event date (from EventModel if available)
                          if (event != null) ...[
                            _DetailRow(
                              icon: Icons.event_outlined,
                              label: 'Tanggal Acara',
                              value:
                                  '${dateFormatter.format(event.startDate)} WIB',
                            ),
                            const SizedBox(height: 8),
                            _DetailRow(
                              icon: Icons.location_on_outlined,
                              label: 'Lokasi',
                              value: '${event.location}, ${event.city}',
                            ),
                            const SizedBox(height: 8),
                          ],
                          _DetailRow(
                            icon: Icons.confirmation_number_outlined,
                            label: 'Jenis Tiket',
                            value: booking.ticketTypeName,
                          ),
                          const SizedBox(height: 8),
                          _DetailRow(
                            icon: Icons.people_outline,
                            label: 'Jumlah Tiket',
                            value: '${booking.quantity} tiket',
                          ),
                          const SizedBox(height: 8),
                          _DetailRow(
                            icon: Icons.calendar_today_outlined,
                            label: 'Tanggal Pemesanan',
                            value:
                                '${dateFormatter.format(booking.createdAt)} WIB',
                          ),
                          if (booking.seatNumbers != null &&
                              booking.seatNumbers!.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            _DetailRow(
                              icon: Icons.event_seat_outlined,
                              label: 'Nomor Kursi',
                              value: booking.seatNumbers!.join(', '),
                            ),
                          ],
                          const SizedBox(height: 8),
                          _DetailRow(
                            icon: Icons.person_outline,
                            label: 'Nama Pemesan',
                            value: booking.ordererName,
                          ),
                          const SizedBox(height: 8),
                          _DetailRow(
                            icon: Icons.attach_money,
                            label: 'Total Pembayaran',
                            value:
                                currencyFormatter.format(booking.totalAmount),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // ── Ticket codes / QR section ───────────────────────
                    if (booking.ticketCodes.isNotEmpty) ...[
                      Text(
                        'Kode Tiket',
                        style: theme.textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      ...booking.ticketCodes.asMap().entries.map(
                            (entry) => Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: _QrTicketCard(
                                index: entry.key + 1,
                                ticketCode: entry.value,
                                total: booking.ticketCodes.length,
                              ),
                            ),
                          ),
                    ],

                    // ── Cancel button ───────────────────────────────────
                    // Tampilkan hanya jika status berhasil DAN tanggal acara
                    // belum lewat (Requirements: 7.6)
                    if (booking.status == BookingStatus.berhasil &&
                        (event == null ||
                            event.startDate.isAfter(DateTime.now()))) ...[
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: _isCancelling
                            ? null
                            : () => _cancelBooking(context),
                        icon: const Icon(Icons.cancel_outlined),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.red,
                          side: const BorderSide(color: Colors.red),
                        ),
                        label: const Text('Batalkan Pemesanan'),
                      ),
                    ],

                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),

            // ── Action buttons (Unduh & Bagikan) ─────────────────────────
            if (booking.status == BookingStatus.berhasil &&
                booking.ticketCodes.isNotEmpty)
              _TicketActionBar(
                isLoading: _isGeneratingPdf,
                onDownload: _downloadTicket,
                onShare: _shareTicket,
              ),
          ],
        ),

        // ── Loading overlay saat generate PDF atau pembatalan ────────────
        if (_isGeneratingPdf || _isCancelling)
          Container(
            color: Colors.black26,
            child: Center(
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 32, vertical: 24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(),
                      const SizedBox(height: 16),
                      Text(_isCancelling
                          ? 'Membatalkan pemesanan...'
                          : 'Membuat PDF tiket...'),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Action bar: Unduh & Bagikan tiket
// ---------------------------------------------------------------------------

class _TicketActionBar extends StatelessWidget {
  const _TicketActionBar({
    required this.isLoading,
    required this.onDownload,
    required this.onShare,
  });

  final bool isLoading;
  final VoidCallback onDownload;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: isLoading ? null : onDownload,
              icon: const Icon(Icons.download_outlined),
              label: const Text('Unduh Tiket'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: FilledButton.icon(
              onPressed: isLoading ? null : onShare,
              icon: const Icon(Icons.share_outlined),
              label: const Text('Bagikan Tiket'),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// QR Code card for a single ticket code
// ---------------------------------------------------------------------------

class _QrTicketCard extends StatelessWidget {
  const _QrTicketCard({
    required this.index,
    required this.ticketCode,
    required this.total,
  });

  final int index;
  final String ticketCode;
  final int total;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            if (total > 1)
              Text(
                'Tiket $index dari $total',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.outline,
                ),
              ),
            if (total > 1) const SizedBox(height: 12),
            QrImageView(
              data: ticketCode,
              version: QrVersions.auto,
              size: 200,
              backgroundColor: Colors.white,
              errorCorrectionLevel: QrErrorCorrectLevel.M,
            ),
            const SizedBox(height: 12),
            SelectableText(
              ticketCode,
              style: theme.textTheme.bodySmall?.copyWith(
                fontFamily: 'monospace',
                letterSpacing: 1.2,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Section card wrapper
// ---------------------------------------------------------------------------

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: child,
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Detail row
// ---------------------------------------------------------------------------

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: theme.colorScheme.outline),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: theme.textTheme.bodySmall,
              ),
              Text(
                value,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Status badge
// ---------------------------------------------------------------------------

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});

  final BookingStatus status;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (status) {
      BookingStatus.berhasil => ('Aktif', const Color(0xFF057A55)),
      BookingStatus.menungguPembayaran => ('Menunggu Pembayaran', const Color(0xFFD97706)),
      BookingStatus.kadaluarsa => ('Kadaluarsa', const Color(0xFF6B7280)),
      BookingStatus.dibatalkan => ('Dibatalkan', const Color(0xFFE02424)),
      BookingStatus.gagal => ('Gagal', const Color(0xFFE02424)),
      BookingStatus.selesai => ('Selesai', const Color(0xFF057A55)),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: 'Poppins',
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}
