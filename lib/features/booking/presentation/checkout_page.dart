import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/router/app_router.dart';
import '../../../core/utils/validators.dart';
import '../../../shared/models/booking_model.dart';
import '../../../shared/models/enums.dart';
import '../domain/checkout_provider.dart';

/// Halaman checkout — menampilkan ringkasan pemesanan, form data pemesan,
/// rincian biaya, dan countdown timer 15 menit.
///
/// Route: `/checkout/:bookingId`
///
/// Requirements: 5.5, 5.6, 5.7, 5.8
class CheckoutPage extends ConsumerStatefulWidget {
  const CheckoutPage({super.key, required this.bookingId});

  final String bookingId;

  @override
  ConsumerState<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends ConsumerState<CheckoutPage> {
  Timer? _timer;
  Duration _remaining = Duration.zero;
  bool _expired = false;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  // ── Timer helpers ──────────────────────────────────────────────────────────

  void _startTimer(DateTime expiresAt) {
    _timer?.cancel();
    _updateRemaining(expiresAt);

    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      _updateRemaining(expiresAt);
    });
  }

  void _updateRemaining(DateTime expiresAt) {
    final now = DateTime.now();
    final diff = expiresAt.difference(now);

    if (diff.isNegative || diff == Duration.zero) {
      setState(() {
        _remaining = Duration.zero;
        _expired = true;
      });
      _timer?.cancel();
      _showExpiredDialog();
    } else {
      setState(() {
        _remaining = diff;
        _expired = false;
      });
    }
  }

  String _formatDuration(Duration d) {
    final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  void _showExpiredDialog() {
    if (!mounted) return;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Waktu Habis'),
        content: const Text(
          'Waktu pemesanan habis. Silakan ulangi proses pemesanan.',
        ),
        actions: [
          ElevatedButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              context.go(AppRoutes.beranda);
            },
            child: const Text('Kembali ke Beranda'),
          ),
        ],
      ),
    );
  }

  // ── Format helpers ─────────────────────────────────────────────────────────

  static String _formatHarga(double harga) {
    if (harga == 0) return 'Gratis';
    return NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    ).format(harga);
  }

  // ── Submit ─────────────────────────────────────────────────────────────────

  Future<void> _lanjutKePembayaran(BookingModel booking) async {
    if (_expired) {
      _showExpiredDialog();
      return;
    }
    context.go('/pembayaran/${booking.id}');
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final bookingAsync = ref.watch(watchBookingProvider(widget.bookingId));

    return bookingAsync.when(
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) => Scaffold(
        appBar: AppBar(title: const Text('Checkout')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline, size: 64, color: Colors.red),
                const SizedBox(height: 16),
                Text(
                  'Pemesanan tidak ditemukan.',
                  style: Theme.of(context).textTheme.titleMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: () => context.go(AppRoutes.beranda),
                  child: const Text('Kembali ke Beranda'),
                ),
              ],
            ),
          ),
        ),
      ),
      data: (booking) {
        final isBookingExpired = booking.isExpired ||
            booking.status == BookingStatus.dibatalkan ||
            booking.status == BookingStatus.kadaluarsa;

        // Mulai timer atau tampilkan dialog kadaluarsa
        if (!_expired) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              if (isBookingExpired) {
                setState(() => _expired = true);
                _showExpiredDialog();
              } else if (booking.expiresAt != null && _timer == null) {
                _startTimer(booking.expiresAt!);
              }
            }
          });
        }

        return _CheckoutContent(
          booking: booking,
          remaining: _remaining,
          expired: _expired,
          formatHarga: _formatHarga,
          formatDuration: _formatDuration,
          onLanjut: () => _lanjutKePembayaran(booking),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Checkout content widget
// ---------------------------------------------------------------------------

class _CheckoutContent extends StatelessWidget {
  const _CheckoutContent({
    required this.booking,
    required this.remaining,
    required this.expired,
    required this.formatHarga,
    required this.formatDuration,
    required this.onLanjut,
  });

  final BookingModel booking;
  final Duration remaining;
  final bool expired;
  final String Function(double) formatHarga;
  final String Function(Duration) formatDuration;
  final VoidCallback onLanjut;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Checkout'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go(AppRoutes.keranjang),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: _CountdownBadge(
              remaining: remaining,
              expired: expired,
              formatDuration: formatDuration,
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Ringkasan Pemesanan ────────────────────────────────────────
            _SectionHeader(title: 'Ringkasan Pemesanan'),
            const SizedBox(height: 8),
            _BookingSummaryCard(booking: booking, formatHarga: formatHarga),
            const SizedBox(height: 20),

            // ── Data Pemesan (read-only) ───────────────────────────────────
            _SectionHeader(title: 'Data Pemesan'),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _InfoRow(icon: Icons.person_outline, label: 'Nama', value: booking.ordererName),
                    const SizedBox(height: 10),
                    _InfoRow(icon: Icons.email_outlined, label: 'Email', value: booking.ordererEmail),
                    const SizedBox(height: 10),
                    _InfoRow(icon: Icons.phone_outlined, label: 'Telepon', value: booking.ordererPhone.isEmpty ? '-' : booking.ordererPhone),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            // ── Rincian Biaya ──────────────────────────────────────────────
            _SectionHeader(title: 'Rincian Biaya'),
            const SizedBox(height: 8),
            _CostBreakdownCard(booking: booking, formatHarga: formatHarga),
            const SizedBox(height: 8),
            Text(
              '* Biaya layanan 2,5% dari subtotal (min. Rp 2.500, maks. Rp 50.000)',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _CheckoutBottomBar(
        totalAmount: booking.totalAmount,
        expired: expired,
        formatHarga: formatHarga,
        onLanjut: onLanjut,
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Countdown badge
// ---------------------------------------------------------------------------

class _CountdownBadge extends StatelessWidget {
  const _CountdownBadge({
    required this.remaining,
    required this.expired,
    required this.formatDuration,
  });

  final Duration remaining;
  final bool expired;
  final String Function(Duration) formatDuration;

  @override
  Widget build(BuildContext context) {
    final isUrgent = remaining.inMinutes < 5;
    final color = expired
        ? Colors.red
        : isUrgent
            ? Colors.orange
            : Colors.green;

    return Semantics(
      label: expired
          ? 'Waktu pemesanan habis'
          : 'Sisa waktu: ${formatDuration(remaining)}',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: 0.5)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.timer_outlined, size: 14, color: color),
            const SizedBox(width: 4),
            Text(
              expired ? 'Habis' : formatDuration(remaining),
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Section header
// ---------------------------------------------------------------------------

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: Theme.of(context).textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
    );
  }
}

// ---------------------------------------------------------------------------
// Booking summary card
// ---------------------------------------------------------------------------

class _BookingSummaryCard extends StatelessWidget {
  const _BookingSummaryCard({
    required this.booking,
    required this.formatHarga,
  });

  final BookingModel booking;
  final String Function(double) formatHarga;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              booking.eventName,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            _SummaryRow(
              label: 'Jenis Tiket',
              value: booking.ticketTypeName,
            ),
            const SizedBox(height: 6),
            _SummaryRow(
              label: 'Jumlah Tiket',
              value: '${booking.quantity} tiket',
            ),
            const SizedBox(height: 6),
            _SummaryRow(
              label: 'Harga per Tiket',
              value: formatHarga(booking.pricePerTicket),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Summary row
// ---------------------------------------------------------------------------

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        Text(
          value,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Info row (read-only)
// ---------------------------------------------------------------------------

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(icon, size: 18, color: theme.colorScheme.outline),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline)),
              Text(value, style: theme.textTheme.bodyMedium),
            ],
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Cost breakdown card
// ---------------------------------------------------------------------------

class _CostBreakdownCard extends StatelessWidget {
  const _CostBreakdownCard({
    required this.booking,
    required this.formatHarga,
  });

  final BookingModel booking;
  final String Function(double) formatHarga;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final subtotal = booking.pricePerTicket * booking.quantity;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            _SummaryRow(
              label: 'Harga Tiket (${booking.quantity}x)',
              value: formatHarga(subtotal),
            ),
            const SizedBox(height: 8),
            _SummaryRow(
              label: 'Biaya Layanan',
              value: formatHarga(booking.serviceFee),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Divider(height: 1),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Total Pembayaran',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  formatHarga(booking.totalAmount),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.primary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Checkout bottom bar
// ---------------------------------------------------------------------------

class _CheckoutBottomBar extends StatelessWidget {
  const _CheckoutBottomBar({
    required this.totalAmount,
    required this.expired,
    required this.formatHarga,
    required this.onLanjut,
  });

  final double totalAmount;
  final bool expired;
  final String Function(double) formatHarga;
  final VoidCallback onLanjut;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: EdgeInsets.fromLTRB(
        16,
        12,
        16,
        12 + MediaQuery.of(context).padding.bottom,
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Row(
        children: [
          // Total
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Total Pembayaran',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  formatHarga(totalAmount),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.primary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),

          // Tombol lanjut
          Semantics(
            label: 'Lanjut ke Pembayaran',
            button: true,
            child: ElevatedButton(
              onPressed: expired ? null : onLanjut,
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(160, 48),
                textStyle: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              child: const Text('Lanjut ke Pembayaran'),
            ),
          ),
        ],
      ),
    );
  }
}
