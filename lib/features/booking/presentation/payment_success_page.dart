import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/router/app_router.dart';
import '../domain/payment_provider.dart';

/// Halaman konfirmasi pembayaran berhasil.
///
/// Menampilkan ringkasan pemesanan, Kode_Tiket, dan QR Code untuk setiap tiket.
/// Dipanggil setelah Midtrans mengkonfirmasi pembayaran berhasil.
///
/// Route: `/pembayaran-berhasil/:bookingId`
///
/// Requirements: 6.3, 6.5, 6.6, 8.1
class PaymentSuccessPage extends ConsumerWidget {
  const PaymentSuccessPage({super.key, required this.bookingId});

  final String bookingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bookingAsync = ref.watch(watchBookingProvider(bookingId));

    return bookingAsync.when(
      loading: () => const _LoadingScaffold(),
      error: (e, _) => _ErrorScaffold(
        message: 'Pemesanan tidak ditemukan.',
        onBack: () => context.go(AppRoutes.beranda),
      ),
      data: (booking) {
        final theme = Theme.of(context);
        final currencyFormat = NumberFormat.currency(
          locale: 'id_ID',
          symbol: 'Rp ',
          decimalDigits: 0,
        );

        return Scaffold(
          backgroundColor: theme.colorScheme.surface,
          appBar: AppBar(
            title: const Text(
              'Pembayaran Berhasil',
              style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w600),
            ),
            automaticallyImplyLeading: false,
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ── Header sukses ──────────────────────────────────────
                _SuccessHeader(),

                const SizedBox(height: 24),

                // ── Ringkasan pemesanan ────────────────────────────────
                _BookingSummaryCard(
                  eventName: booking.eventName,
                  ticketTypeName: booking.ticketTypeName,
                  quantity: booking.quantity,
                  totalAmount: booking.totalAmount,
                  currencyFormat: currencyFormat,
                ),

                const SizedBox(height: 24),

                // ── QR Code tiket ──────────────────────────────────────
                if (booking.ticketCodes.isNotEmpty) ...[
                  Text(
                    'Tiket Anda',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontFamily: 'Poppins',
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ...booking.ticketCodes.asMap().entries.map(
                    (entry) => Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: _TicketQrCard(
                        ticketCode: entry.value,
                        ticketNumber: entry.key + 1,
                        totalTickets: booking.ticketCodes.length,
                      ),
                    ),
                  ),
                ] else ...[
                  // Tiket sedang disiapkan (webhook belum diproses)
                  _TicketPendingCard(),
                ],

                const SizedBox(height: 32),

                // ── Tombol aksi ────────────────────────────────────────
                Semantics(
                  label: 'Lihat Tiket Saya',
                  child: ElevatedButton.icon(
                    onPressed: () => context.go(AppRoutes.tiketSaya),
                    icon: const Icon(Icons.confirmation_number_outlined),
                    label: const Text(
                      'Lihat Tiket Saya',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                Semantics(
                  label: 'Kembali ke Beranda',
                  child: OutlinedButton.icon(
                    onPressed: () => context.go(AppRoutes.beranda),
                    icon: const Icon(Icons.home_outlined),
                    label: const Text(
                      'Kembali ke Beranda',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                  ),
                ),

                const SizedBox(height: 24),
              ],
            ),
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Header sukses
// ---------------------------------------------------------------------------

class _SuccessHeader extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Semantics(
      label: 'Pembayaran berhasil',
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 24),
        decoration: BoxDecoration(
          color: Colors.green.shade50,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.green.shade200),
        ),
        child: Column(
          children: [
            const Icon(
              Icons.check_circle,
              color: Colors.green,
              size: 72,
            ),
            const SizedBox(height: 16),
            Text(
              'Pembayaran Berhasil!',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w700,
                color: Colors.green.shade800,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Tiket Anda telah berhasil dipesan. '
              'Tunjukkan QR Code di bawah saat memasuki acara.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: Colors.green.shade700,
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
// Kartu ringkasan pemesanan
// ---------------------------------------------------------------------------

class _BookingSummaryCard extends StatelessWidget {
  const _BookingSummaryCard({
    required this.eventName,
    required this.ticketTypeName,
    required this.quantity,
    required this.totalAmount,
    required this.currencyFormat,
  });

  final String eventName;
  final String ticketTypeName;
  final int quantity;
  final double totalAmount;
  final NumberFormat currencyFormat;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Ringkasan Pemesanan',
              style: theme.textTheme.titleMedium?.copyWith(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w700,
              ),
            ),
            const Divider(height: 24),
            _SummaryRow(label: 'Acara', value: eventName),
            const SizedBox(height: 8),
            _SummaryRow(label: 'Jenis Tiket', value: ticketTypeName),
            const SizedBox(height: 8),
            _SummaryRow(label: 'Jumlah Tiket', value: '$quantity tiket'),
            const Divider(height: 24),
            _SummaryRow(
              label: 'Total Pembayaran',
              value: currencyFormat.format(totalAmount),
              isTotal: true,
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.isTotal = false,
  });

  final String label;
  final String value;
  final bool isTotal;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 2,
          child: Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontFamily: 'Poppins',
            ),
          ),
        ),
        Expanded(
          flex: 3,
          child: Text(
            value,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontFamily: 'Poppins',
              fontWeight: isTotal ? FontWeight.w700 : FontWeight.w500,
              color: isTotal ? theme.colorScheme.primary : null,
            ),
            textAlign: TextAlign.end,
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Kartu QR Code tiket
// ---------------------------------------------------------------------------

class _TicketQrCard extends StatelessWidget {
  const _TicketQrCard({
    required this.ticketCode,
    required this.ticketNumber,
    required this.totalTickets,
  });

  final String ticketCode;
  final int ticketNumber;
  final int totalTickets;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            if (totalTickets > 1) ...[
              Text(
                'Tiket $ticketNumber dari $totalTickets',
                style: theme.textTheme.labelLarge?.copyWith(
                  fontFamily: 'Poppins',
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(height: 16),
            ],

            // QR Code
            Semantics(
              label: 'QR Code untuk Kode Tiket $ticketCode',
              child: QrImageView(
                data: ticketCode,
                version: QrVersions.auto,
                size: 200.0,
                backgroundColor: Colors.white,
                errorStateBuilder: (ctx, err) => const SizedBox(
                  width: 200,
                  height: 200,
                  child: Center(
                    child: Text(
                      'Gagal memuat QR Code',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 16),

            // Label Kode_Tiket
            Text(
              'Kode_Tiket',
              style: theme.textTheme.labelMedium?.copyWith(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w600,
                color: theme.colorScheme.onSurfaceVariant,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 4),
            SelectableText(
              ticketCode,
              style: theme.textTheme.bodySmall?.copyWith(
                fontFamily: 'monospace',
                color: theme.colorScheme.onSurface,
                letterSpacing: 0.5,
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
// Kartu tiket sedang disiapkan (ticketCodes belum tersedia)
// ---------------------------------------------------------------------------

class _TicketPendingCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(
              'Tiket Sedang Disiapkan',
              style: theme.textTheme.titleMedium?.copyWith(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'QR Code tiket Anda sedang diproses. '
              'Halaman ini akan diperbarui secara otomatis.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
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
// Loading scaffold
// ---------------------------------------------------------------------------

class _LoadingScaffold extends StatelessWidget {
  const _LoadingScaffold();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pembayaran Berhasil'),
        automaticallyImplyLeading: false,
      ),
      body: const Center(child: CircularProgressIndicator()),
    );
  }
}

// ---------------------------------------------------------------------------
// Error scaffold
// ---------------------------------------------------------------------------

class _ErrorScaffold extends StatelessWidget {
  const _ErrorScaffold({
    required this.message,
    required this.onBack,
  });

  final String message;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pembayaran Berhasil'),
        automaticallyImplyLeading: false,
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 64, color: Colors.red),
              const SizedBox(height: 16),
              Text(
                message,
                style: Theme.of(context).textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: onBack,
                child: const Text('Kembali ke Beranda'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
